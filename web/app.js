(() => {
  const mode = document.querySelector("#targetMode");
  const commandText = document.querySelector("#commandText");
  const copyButton = document.querySelector("#copyCommand");
  const copyButtonLabel = copyButton?.querySelector("span");
  const fields = document.querySelectorAll("[data-fields]");
  const inputs = document.querySelectorAll(".command-card input, .command-card select");
  const replayButton = document.querySelector("#replayBeacon");
  const replayButtonLabel = replayButton?.querySelector("span");
  const pageBackdrop = document.querySelector(".page-backdrop");
  const themedSections = [...document.querySelectorAll("[data-page-theme]")];
  const themeColorMeta = document.querySelector('meta[name="theme-color"]');

  const rootStyles = getComputedStyle(document.documentElement);
  const pageThemeColors = {
    red: rootStyles.getPropertyValue("--tomato").trim(),
    yellow: rootStyles.getPropertyValue("--yellow").trim(),
    blue: rootStyles.getPropertyValue("--blue").trim()
  };

  function setPageTheme(theme, animate = true) {
    const color = pageThemeColors[theme] || pageThemeColors.red;
    document.documentElement.dataset.activeTheme = theme;
    themeColorMeta?.setAttribute("content", color);

    if (!pageBackdrop) return;

    if (!window.gsap || !animate) {
      pageBackdrop.style.backgroundColor = color;
      return;
    }

    window.gsap.to(pageBackdrop, {
      backgroundColor: color,
      duration: 0.4,
      ease: "power2.out",
      overwrite: true
    });
  }

  setPageTheme("red", false);

  function shellQuote(value) {
    return `"${String(value).replaceAll("\\", "\\\\").replaceAll('"', '\\"')}"`;
  }

  function rectValue() {
    const x = document.querySelector("#rectX").value.trim() || "760";
    const y = document.querySelector("#rectY").value.trim() || "420";
    const width = document.querySelector("#rectW").value.trim() || "128";
    const height = document.querySelector("#rectH").value.trim() || "44";
    return `${x},${y},${width},${height}`;
  }

  function updateVisibleFields() {
    fields.forEach((group) => {
      group.classList.toggle("hidden", group.dataset.fields !== mode.value);
    });
  }

  function buildCommand() {
    const message = document.querySelector("#message").value.trim() || "看这里";
    const style = document.querySelector("#beaconStyle").value;
    const duration = document.querySelector("#duration").value.trim() || "2.6";
    const parts = ["./scripts/showme"];

    if (mode.value === "rect") {
      parts.push("--rect", rectValue());
    }

    if (mode.value === "point") {
      const x = document.querySelector("#pointX").value.trim() || "62%";
      const y = document.querySelector("#pointY").value.trim() || "38%";
      parts.push("--x", x, "--y", y);
    }

    if (mode.value === "cursor") {
      parts.push("--cursor");
    }

    if (mode.value === "demo") {
      parts.push("--demo");
    }

    parts.push("--message", shellQuote(message), "--style", style, "--duration", duration);
    commandText.textContent = parts.join(" ");
  }

  function setCopyFeedback(label) {
    if (!copyButtonLabel) return;
    copyButtonLabel.textContent = label;
    window.setTimeout(() => {
      copyButtonLabel.textContent = "复制命令";
    }, 1500);
  }

  async function copyCommand() {
    const text = commandText.textContent;

    try {
      await navigator.clipboard.writeText(text);
      setCopyFeedback("已复制");
      return;
    } catch {
      const textarea = document.createElement("textarea");
      textarea.value = text;
      textarea.setAttribute("readonly", "");
      textarea.style.position = "fixed";
      textarea.style.opacity = "0";
      document.body.appendChild(textarea);
      textarea.select();
      const copied = document.execCommand("copy");
      textarea.remove();
      setCopyFeedback(copied ? "已复制" : "请手动复制");
    }
  }

  inputs.forEach((input) => {
    input.addEventListener("input", () => {
      updateVisibleFields();
      buildCommand();
    });
    input.addEventListener("change", () => {
      updateVisibleFields();
      buildCommand();
    });
  });

  copyButton?.addEventListener("click", copyCommand);
  updateVisibleFields();
  buildCommand();

  const processStage = document.querySelector(".process-stage");
  const processSteps = [...document.querySelectorAll("[data-process-step]")];
  let processAnimation;

  function setProcessStep(index, animate = true) {
    if (!processStage) return;

    const safeIndex = Math.max(0, Math.min(index, processSteps.length - 1));
    processStage.dataset.step = String(safeIndex);
    processSteps.forEach((step, stepIndex) => {
      const active = stepIndex === safeIndex;
      step.classList.toggle("active", active);
      if (active) {
        step.setAttribute("aria-current", "step");
      } else {
        step.removeAttribute("aria-current");
      }
    });

    if (!animate || !window.gsap) return;

    processAnimation?.kill();
    window.gsap.set(
      processStage.querySelectorAll(".process-layer, .process-target, .process-beacon span, .scan-line"),
      { clearProps: "all" }
    );

    if (safeIndex === 0) {
      processAnimation = window.gsap.fromTo(
        ".ask-bubble",
        { y: 18, rotation: -4, autoAlpha: 0 },
        { y: 0, rotation: -2, autoAlpha: 1, duration: 0.48, ease: "back.out(1.5)" }
      );
    }

    if (safeIndex === 1) {
      processAnimation = window.gsap.timeline({ defaults: { ease: "power3.out" } });
      processAnimation
        .fromTo(".process-target", { scale: 0.88, autoAlpha: 0 }, { scale: 1, autoAlpha: 1, duration: 0.38 })
        .fromTo(".scan-layer", { scale: 1.18, autoAlpha: 0 }, { scale: 1, autoAlpha: 1, duration: 0.42 }, "<")
        .fromTo(
          ".scan-line",
          { y: 0 },
          { y: 104, duration: 0.9, repeat: 1, yoyo: true, ease: "sine.inOut" },
          0.15
        );
    }

    if (safeIndex === 2) {
      processAnimation = window.gsap.timeline({ defaults: { ease: "power3.out" } });
      processAnimation
        .fromTo(".process-target", { scale: 0.92, autoAlpha: 0 }, { scale: 1, autoAlpha: 1, duration: 0.32 })
        .fromTo(
          ".process-beacon span",
          { scale: 0.35, autoAlpha: 0.95 },
          { scale: 1.12, autoAlpha: 0.15, duration: 0.82, stagger: 0.1 },
          0.08
        )
        .fromTo(
          ".reveal-label",
          { y: 18, rotation: 4, autoAlpha: 0 },
          { y: 0, rotation: 2, autoAlpha: 1, duration: 0.44, ease: "back.out(1.6)" },
          0.32
        );
    }
  }

  setProcessStep(0, false);

  const gsap = window.gsap;
  const ScrollTrigger = window.ScrollTrigger;
  const reduceMotionQuery = window.matchMedia("(prefers-reduced-motion: reduce)");
  let beaconTimeline;

  function playBeacon() {
    const rings = [...document.querySelectorAll(".hero-beacon-ring")];
    const cursor = document.querySelector(".screen-cursor");
    const callout = document.querySelector(".beacon-callout");

    if (!gsap || reduceMotionQuery.matches) {
      rings.forEach((ring, index) => {
        ring.style.opacity = index === 0 ? "0.8" : "0";
      });
      if (replayButtonLabel) replayButtonLabel.textContent = "指引已显示";
      window.setTimeout(() => {
        if (replayButtonLabel) replayButtonLabel.textContent = "重放指引";
      }, 1200);
      return;
    }

    beaconTimeline?.kill();
    gsap.killTweensOf([...rings, cursor, callout]);

    beaconTimeline = gsap.timeline({
      defaults: { ease: "power3.out" },
      onComplete: () => gsap.set(rings, { autoAlpha: 0 })
    });

    beaconTimeline
      .set(rings, { autoAlpha: 0 })
      .fromTo(
        cursor,
        { x: -120, y: 72, rotation: -14, autoAlpha: 0.2 },
        { x: 0, y: 0, rotation: 0, autoAlpha: 1, duration: 0.72 }
      )
      .fromTo(
        rings,
        { scale: 0.35, autoAlpha: 0.96 },
        { scale: 1.45, autoAlpha: 0, duration: 0.95, stagger: 0.13 },
        0.35
      )
      .fromTo(
        callout,
        { y: 18, rotation: 2, scale: 0.94, autoAlpha: 0 },
        { y: 0, rotation: -1, scale: 1, autoAlpha: 1, duration: 0.46, ease: "back.out(1.7)" },
        0.48
      );
  }

  replayButton?.addEventListener("click", playBeacon);

  if (!gsap) {
    document.documentElement.classList.add("motion-fallback");
    playBeacon();
    return;
  }

  if (ScrollTrigger) {
    gsap.registerPlugin(ScrollTrigger);
  }

  const media = gsap.matchMedia();
  media.add(
    {
      reduceMotion: "(prefers-reduced-motion: reduce)",
      desktop: "(min-width: 821px)",
      finePointer: "(hover: hover) and (pointer: fine)"
    },
    (context) => {
      const { reduceMotion, desktop, finePointer } = context.conditions;

      if (ScrollTrigger) {
        themedSections.forEach((section) => {
          const activateTheme = () => setPageTheme(section.dataset.pageTheme, !reduceMotion);
          ScrollTrigger.create({
            trigger: section,
            start: "top 55%",
            end: "bottom 55%",
            onEnter: activateTheme,
            onEnterBack: activateTheme
          });
        });
      }

      if (reduceMotion) {
        document.querySelectorAll(".reveal").forEach((element) => {
          element.style.removeProperty("opacity");
          element.style.removeProperty("visibility");
          element.style.removeProperty("transform");
        });
        playBeacon();
        return;
      }

      const intro = gsap.timeline({
        defaults: { duration: 0.72, ease: "power4.out" },
        onComplete: playBeacon
      });

      intro
        .from(".site-header", { y: -24, autoAlpha: 0, duration: 0.55 })
        .from(".hero-eyebrow", { y: 18, rotation: -4, autoAlpha: 0, duration: 0.48 }, 0.08)
        .from(".hero-line", { yPercent: 115, rotation: 3, autoAlpha: 0, stagger: 0.09 }, 0.12)
        .from(".hero-bottom", { y: 24, autoAlpha: 0, duration: 0.58 }, 0.42)
        .from(
          ".hero-stage",
          { y: 34, rotation: 7, scale: 0.88, autoAlpha: 0, duration: 0.9, ease: "back.out(1.25)" },
          0.2
        )
        .from(".burst, .replay-button", { scale: 0.4, rotation: -10, autoAlpha: 0, stagger: 0.09 }, 0.68)
        .from(".hero-orbit", { scale: 0.7, autoAlpha: 0, stagger: 0.08, duration: 0.46 }, 0.72);

      if (ScrollTrigger) {
        gsap.set(".reveal", { y: 42, autoAlpha: 0 });
        ScrollTrigger.batch(".reveal", {
          start: "top 88%",
          once: true,
          interval: 0.08,
          batchMax: 4,
          onEnter: (batch) => {
            gsap.to(batch, {
              y: 0,
              autoAlpha: 1,
              duration: 0.68,
              stagger: 0.07,
              ease: "power3.out",
              overwrite: true
            });
          }
        });

        gsap.to(".marquee-track", {
          xPercent: -18,
          ease: "none",
          scrollTrigger: {
            trigger: ".hero-marquee",
            start: "top bottom",
            end: "bottom top",
            scrub: 1
          }
        });

        if (desktop) {
          gsap.to(".hero-stage", {
            y: -44,
            rotation: -1.4,
            ease: "none",
            scrollTrigger: {
              trigger: ".hero",
              start: "top top",
              end: "bottom top",
              scrub: 1
            }
          });

          gsap.to(".hero-orbit-one", {
            x: 80,
            y: 52,
            rotation: 28,
            ease: "none",
            scrollTrigger: {
              trigger: ".hero",
              start: "top top",
              end: "bottom top",
              scrub: 1
            }
          });

          gsap.to(".hero-orbit-two", {
            x: -60,
            y: -42,
            rotation: -24,
            ease: "none",
            scrollTrigger: {
              trigger: ".hero",
              start: "top top",
              end: "bottom top",
              scrub: 1
            }
          });

          processSteps.forEach((step, index) => {
            ScrollTrigger.create({
              trigger: step,
              start: "top 58%",
              end: "bottom 42%",
              onEnter: () => setProcessStep(index),
              onEnterBack: () => setProcessStep(index)
            });
          });
        }

        const refresh = () => ScrollTrigger.refresh();
        document.fonts?.ready.then(refresh);
      }

      if (finePointer) {
        const cursorEcho = document.querySelector(".cursor-echo");
        gsap.set(cursorEcho, { xPercent: -50, yPercent: -50, autoAlpha: 0 });
        const xTo = gsap.quickTo(cursorEcho, "x", { duration: 0.28, ease: "power3" });
        const yTo = gsap.quickTo(cursorEcho, "y", { duration: 0.28, ease: "power3" });

        const moveCursor = (event) => {
          gsap.set(cursorEcho, { autoAlpha: 1 });
          xTo(event.clientX);
          yTo(event.clientY);
        };

        const hideCursor = () => gsap.to(cursorEcho, { autoAlpha: 0, duration: 0.18 });
        window.addEventListener("pointermove", moveCursor, { passive: true });
        document.documentElement.addEventListener("mouseleave", hideCursor);

        return () => {
          window.removeEventListener("pointermove", moveCursor);
          document.documentElement.removeEventListener("mouseleave", hideCursor);
        };
      }
    }
  );
})();
