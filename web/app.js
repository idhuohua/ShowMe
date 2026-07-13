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
  const navigationLinks = [...document.querySelectorAll('.site-header a[href^="#"]')];

  const rootStyles = getComputedStyle(document.documentElement);
  const pageThemeColors = {
    red: rootStyles.getPropertyValue("--paper").trim(),
    yellow: rootStyles.getPropertyValue("--paper").trim(),
    blue: rootStyles.getPropertyValue("--paper").trim()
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

  function setActiveNavigation(section) {
    const sectionId = section?.id;

    navigationLinks.forEach((link) => {
      const active =
        link.getAttribute("href") === `#${sectionId}` ||
        (sectionId === "composer" && link.classList.contains("nav-cta"));
      link.classList.toggle("is-active", active);
      if (active) {
        link.setAttribute("aria-current", "location");
      } else {
        link.removeAttribute("aria-current");
      }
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
    let layoutChanged = false;

    fields.forEach((group) => {
      const shouldHide = group.dataset.fields !== mode.value;
      layoutChanged ||= group.classList.contains("hidden") !== shouldHide;
      group.classList.toggle("hidden", shouldHide);
    });

    if (layoutChanged) {
      window.requestAnimationFrame(() => window.ScrollTrigger?.refresh());
    }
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
  } else {
    document.documentElement.classList.add("motion-fallback");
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
        themedSections.forEach((section, index) => {
          const activateSection = () => {
            setPageTheme(section.dataset.pageTheme, !reduceMotion);
          };

          ScrollTrigger.create({
            id: `section-${section.id}`,
            trigger: section,
            start: "clamp(top 48%)",
            end: "clamp(bottom 48%)",
            refreshPriority: index,
            onEnter: activateSection,
            onEnterBack: activateSection
          });
        });

        const updateActiveNavigation = () => {
          const probe = window.innerHeight * 0.48;
          const activeSection =
            themedSections.find((section) => {
              const bounds = section.getBoundingClientRect();
              return bounds.top <= probe && bounds.bottom > probe;
            }) || themedSections.at(-1);

          setActiveNavigation(activeSection);
        };

        ScrollTrigger.create({
          id: "section-navigation",
          start: 0,
          end: "max",
          onUpdate: updateActiveNavigation,
          onRefresh: updateActiveNavigation
        });

        updateActiveNavigation();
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
        gsap.to(".scroll-progress span", {
          scaleX: 1,
          ease: "none",
          scrollTrigger: {
            id: "page-progress",
            start: 0,
            end: "max",
            scrub: 0.2
          }
        });

        const revealSelector = ".reveal:not(.scroll-managed)";
        gsap.set(revealSelector, { y: 36, autoAlpha: 0 });
        ScrollTrigger.batch(revealSelector, {
          start: "top 88%",
          once: true,
          interval: 0.08,
          batchMax: 4,
          onEnter: (batch) => {
            gsap.to(batch, {
              y: 0,
              autoAlpha: 1,
              duration: 0.72,
              stagger: 0.07,
              ease: "power2.out",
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

        gsap.utils.toArray(".process-heading h2 span, .install-heading h2 span").forEach((underline) => {
          gsap.to(underline, {
            backgroundSize: "100% 3px",
            ease: "none",
            scrollTrigger: {
              trigger: underline,
              start: "top 82%",
              end: "bottom 58%",
              scrub: 0.5
            }
          });
        });

        if (desktop) {
          gsap.to(".hero-copy", {
            y: -76,
            autoAlpha: 0.28,
            ease: "none",
            scrollTrigger: {
              trigger: ".hero",
              start: "top top",
              end: "bottom 32%",
              scrub: 0.8
            }
          });

          gsap.to(".hero-stage", {
            y: -78,
            rotation: -1.2,
            scale: 0.965,
            ease: "none",
            scrollTrigger: {
              trigger: ".hero",
              start: "top top",
              end: "bottom 24%",
              scrub: 0.9
            }
          });

          gsap.to(".mock-content", {
            y: -24,
            ease: "none",
            scrollTrigger: {
              trigger: ".hero",
              start: "top top",
              end: "bottom 28%",
              scrub: 1.1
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

          gsap.fromTo(
            ".process-stage",
            { rotation: -0.55 },
            {
              rotation: 0.55,
              ease: "none",
              scrollTrigger: {
                trigger: ".process-showcase",
                start: "top 78%",
                end: "bottom 22%",
                scrub: 1.1
              }
            }
          );
        }

        gsap.to(".process-grid", {
          backgroundPosition: "72px 108px",
          ease: "none",
          scrollTrigger: {
            trigger: ".process-showcase",
            start: "top bottom",
            end: "bottom top",
            scrub: 1.2
          }
        });

        gsap.to(".story-progress span", {
          scaleY: 1,
          ease: "none",
          scrollTrigger: {
            trigger: ".story-steps",
            start: "top 58%",
            end: "bottom 52%",
            scrub: 0.35
          }
        });

        processSteps.forEach((step, index) => {
          ScrollTrigger.create({
            id: `process-step-${index + 1}`,
            trigger: step,
            start: "top 58%",
            end: "bottom 42%",
            onEnter: () => setProcessStep(index),
            onEnterBack: () => setProcessStep(index)
          });

          gsap.fromTo(
            step.querySelectorAll(".step-tag, h3, p:last-child"),
            { x: 34, autoAlpha: 0.24 },
            {
              x: 0,
              autoAlpha: 1,
              stagger: 0.05,
              ease: "none",
              scrollTrigger: {
                trigger: step,
                start: "top 78%",
                end: "top 48%",
                scrub: 0.55
              }
            }
          );
        });

        const contractClipStart = desktop ? "inset(0 100% 0 0)" : "inset(0 0 100% 0)";
        gsap.fromTo(
          ".contract-cards",
          { clipPath: contractClipStart },
          {
            clipPath: "inset(0 0% 0 0)",
            ease: "none",
            scrollTrigger: {
              trigger: ".contract-cards",
              start: "top 88%",
              end: "top 42%",
              scrub: 0.65
            }
          }
        );

        gsap.from(".contract-card > *", {
          y: 28,
          autoAlpha: 0,
          duration: 0.62,
          stagger: 0.055,
          ease: "power2.out",
          scrollTrigger: {
            trigger: ".contract-cards",
            start: "top 64%",
            toggleActions: "play none none reverse"
          }
        });

        const composerTimeline = gsap.timeline({
          defaults: { ease: "none" },
          scrollTrigger: {
            trigger: ".composer-section",
            start: "top 88%",
            end: "center 52%",
            scrub: 0.8
          }
        });

        composerTimeline
          .fromTo(
            ".command-card",
            {
              y: desktop ? 112 : 72,
              rotation: desktop ? 1.8 : 0,
              clipPath: "inset(0 0 22% 0)",
              autoAlpha: 0.36
            },
            { y: 0, rotation: 0, clipPath: "inset(0 0 0% 0)", autoAlpha: 1, duration: 0.68 },
            0
          )
          .fromTo(
            ".command-card-top, .command-card label",
            { y: 16, autoAlpha: 0 },
            { y: 0, autoAlpha: 1, stagger: 0.025, duration: 0.3 },
            0.24
          )
          .fromTo(
            ".command-output",
            { y: 20, autoAlpha: 0 },
            { y: 0, autoAlpha: 1, duration: 0.28 },
            0.52
          );

        const installClipStart = desktop ? "inset(0 100% 0 0)" : "inset(0 0 100% 0)";
        gsap.fromTo(
          ".install-grid",
          { clipPath: installClipStart },
          {
            clipPath: "inset(0 0% 0 0)",
            ease: "none",
            scrollTrigger: {
              trigger: ".install-grid",
              start: "top 90%",
              end: "top 46%",
              scrub: 0.65
            }
          }
        );

        gsap.from(".install-card > *", {
          y: 30,
          autoAlpha: 0,
          duration: 0.68,
          stagger: 0.06,
          ease: "power2.out",
          scrollTrigger: {
            trigger: ".install-grid",
            start: "top 65%",
            toggleActions: "play none none reverse"
          }
        });

        gsap.from(".footer-mark img", {
          y: 20,
          rotation: -12,
          autoAlpha: 0,
          duration: 0.7,
          ease: "back.out(1.4)",
          scrollTrigger: {
            trigger: "footer",
            start: "top 90%",
            toggleActions: "play none none reverse"
          }
        });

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
