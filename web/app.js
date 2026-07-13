(() => {
  const pageBackdrop = document.querySelector(".page-backdrop");
  const themedSections = [...document.querySelectorAll("[data-page-theme]")];
  const themeColorMeta = document.querySelector('meta[name="theme-color"]');
  const navigationLinks = [...document.querySelectorAll('.site-header a[href^="#"]')];
  const caseVideo = document.querySelector("#caseVideo");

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
      const active = link.getAttribute("href") === `#${sectionId}`;
      link.classList.toggle("is-active", active);
      if (active) {
        link.setAttribute("aria-current", "location");
      } else {
        link.removeAttribute("aria-current");
      }
    });
  }

  setPageTheme("red", false);

  const reducedMotionPreference = window.matchMedia("(prefers-reduced-motion: reduce)");
  const syncCaseVideoMotion = () => {
    if (!caseVideo) return;
    if (reducedMotionPreference.matches) {
      caseVideo.pause();
      caseVideo.removeAttribute("autoplay");
      return;
    }
    caseVideo.setAttribute("autoplay", "");
    caseVideo.play().catch(() => {});
  };
  reducedMotionPreference.addEventListener?.("change", syncCaseVideoMotion);
  syncCaseVideoMotion();

  const processStage = document.querySelector(".process-stage");
  const processSteps = [...document.querySelectorAll("[data-process-step]")];
  const processPrevButton = document.querySelector("#processPrev");
  const processNextButton = document.querySelector("#processNext");
  const processStepCount = document.querySelector("#processStepCount");
  const processProgress = document.querySelector(".story-progress span");
  let processAnimation;
  let storyStepAnimation;
  let currentProcessStep = -1;

  function setProcessStep(index, animate = true, replay = false) {
    if (!processStage) return;

    const safeIndex = Math.max(0, Math.min(index, processSteps.length - 1));
    if (safeIndex === currentProcessStep && !replay) return;
    currentProcessStep = safeIndex;
    processStage.dataset.step = String(safeIndex);
    processSteps.forEach((step, stepIndex) => {
      const active = stepIndex === safeIndex;
      step.classList.toggle("active", active);
      step.setAttribute("aria-pressed", String(active));
      if (active) {
        step.setAttribute("aria-current", "step");
      } else {
        step.removeAttribute("aria-current");
      }
    });
    processPrevButton?.toggleAttribute("disabled", safeIndex === 0);
    processNextButton?.toggleAttribute("disabled", safeIndex === processSteps.length - 1);
    if (processStepCount) {
      processStepCount.textContent = `${safeIndex + 1} / ${processSteps.length}`;
    }

    const progress = processSteps.length > 1 ? safeIndex / (processSteps.length - 1) : 1;
    const reduceProcessMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    if (processProgress && (!animate || !window.gsap || reduceProcessMotion)) {
      processProgress.style.transform = `scaleY(${progress})`;
    }

    if (!animate || !window.gsap || reduceProcessMotion) return;

    processAnimation?.kill();
    storyStepAnimation?.kill();
    window.gsap.set(
      processStage.querySelectorAll(".process-layer, .process-target, .scan-line"),
      { clearProps: "all" }
    );
    window.gsap.to(processProgress, {
      scaleY: progress,
      duration: 0.32,
      ease: "power2.out",
      overwrite: true
    });

    storyStepAnimation = window.gsap.fromTo(
      processSteps[safeIndex].querySelectorAll(".step-tag, h3, p:last-child"),
      { x: 18, autoAlpha: 0.52 },
      { x: 0, autoAlpha: 1, duration: 0.38, stagger: 0.045, ease: "power2.out", overwrite: true }
    );

    if (safeIndex === 0) {
      processAnimation = window.gsap.fromTo(
        processStage.querySelector(".ask-bubble"),
        { y: 18, rotation: -4, autoAlpha: 0 },
        { y: 0, rotation: -2, autoAlpha: 1, duration: 0.48, ease: "back.out(1.5)" }
      );
    }

    if (safeIndex === 1) {
      processAnimation = window.gsap.timeline({ defaults: { ease: "power3.out" } });
      processAnimation
        .fromTo(processStage.querySelector(".process-target"), { scale: 0.88, autoAlpha: 0 }, { scale: 1, autoAlpha: 1, duration: 0.38 })
        .fromTo(processStage.querySelector(".scan-layer"), { scale: 1.18, autoAlpha: 0 }, { scale: 1, autoAlpha: 1, duration: 0.42 }, "<")
        .fromTo(
          processStage.querySelector(".scan-line"),
          { y: 0 },
          { y: 104, duration: 0.9, repeat: 1, yoyo: true, ease: "sine.inOut" },
          0.15
        );
    }

    if (safeIndex === 2) {
      processAnimation = window.gsap.timeline({ defaults: { ease: "power3.out" } });
      processAnimation
        .fromTo(processStage.querySelector(".process-target"), { scale: 0.92, autoAlpha: 0 }, { scale: 1, autoAlpha: 1, duration: 0.32 })
        .fromTo(
          processStage.querySelector(".guide-connector"),
          { autoAlpha: 0, clipPath: "inset(0 100% 0 0)" },
          { autoAlpha: 1, clipPath: "inset(0 0% 0 0)", duration: 0.42, ease: "power2.out" },
          0.08
        )
        .fromTo(
          processStage.querySelector(".process-pointer"),
          { x: -80, y: 48, rotation: -10, autoAlpha: 0 },
          { x: 0, y: 0, rotation: 0, autoAlpha: 1, duration: 0.56 },
          0.08
        )
        .fromTo(
          processStage.querySelector(".click-feedback"),
          { scale: 0.65, autoAlpha: 0 },
          { scale: 1, autoAlpha: 1, duration: 0.24, ease: "power2.out" },
          0.38
        )
        .fromTo(
          processStage.querySelector(".reveal-label"),
          { y: 14, scale: 0.96, autoAlpha: 0 },
          { y: 0, scale: 1, autoAlpha: 1, duration: 0.4, ease: "back.out(1.35)" },
          0.32
        );
    }
  }

  setProcessStep(0, false);

  function navigateProcessStep(index) {
    const safeIndex = Math.max(0, Math.min(index, processSteps.length - 1));
    setProcessStep(safeIndex, true, true);
    processSteps[safeIndex]?.scrollIntoView({
      behavior: window.matchMedia("(prefers-reduced-motion: reduce)").matches ? "auto" : "smooth",
      block: "center"
    });
  }

  processSteps.forEach((step, index) => {
    const selectStep = () => navigateProcessStep(index);
    step.addEventListener("click", selectStep);
    step.addEventListener("keydown", (event) => {
      if (event.key === "Enter" || event.key === " ") {
        event.preventDefault();
        selectStep();
      }
    });
  });
  processPrevButton?.addEventListener("click", () => navigateProcessStep(currentProcessStep - 1));
  processNextButton?.addEventListener("click", () => navigateProcessStep(currentProcessStep + 1));

  const gsap = window.gsap;
  const ScrollTrigger = window.ScrollTrigger;

  if (!gsap) {
    document.documentElement.classList.add("motion-fallback");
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
      mobile: "(max-width: 820px)"
    },
    (context) => {
      const { reduceMotion, desktop } = context.conditions;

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
        return;
      }

      const intro = gsap.timeline({
        defaults: { duration: 0.72, ease: "power4.out" }
      });

      intro
        .from(".site-header", { y: -24, autoAlpha: 0, duration: 0.55 })
        .from(".hero-eyebrow", { y: 18, rotation: -4, autoAlpha: 0, duration: 0.48 }, 0.08)
        .from(".hero-line", { yPercent: 115, rotation: 3, autoAlpha: 0, stagger: 0.09 }, 0.12)
        .from(".hero-bottom", { y: 24, autoAlpha: 0, duration: 0.58 }, 0.42)
        .from(
          ".mouse-visual",
          { y: 34, rotation: 3, scale: 0.86, autoAlpha: 0, duration: 0.92, ease: "back.out(1.2)" },
          0.2
        )
        .from(".mouse-note, .mouse-spec, .mouse-caption", { y: 12, scale: 0.72, autoAlpha: 0, stagger: 0.07 }, 0.66)
        .from(".hero-orbit", { scale: 0.7, autoAlpha: 0, stagger: 0.08, duration: 0.46 }, 0.72);

      const marqueeTrack = document.querySelector(".marquee-track");
      const marqueeGroup = document.querySelector(".marquee-group");
      let marqueeTween;
      let marqueeResizeObserver;
      let marqueeResizeFrame;
      if (marqueeTrack && marqueeGroup) {
        const pixelsPerSecond = desktop ? 72 : 56;
        marqueeTween = gsap.fromTo(
          marqueeTrack,
          { xPercent: 0 },
          {
            xPercent: -50,
            duration: marqueeGroup.getBoundingClientRect().width / pixelsPerSecond,
            repeat: -1,
            ease: "none"
          }
        );

        marqueeResizeObserver = new ResizeObserver(() => {
          window.cancelAnimationFrame(marqueeResizeFrame);
          marqueeResizeFrame = window.requestAnimationFrame(() => {
            const progress = marqueeTween.progress();
            const duration = marqueeGroup.getBoundingClientRect().width / pixelsPerSecond;
            marqueeTween.duration(duration).progress(progress);
          });
        });
        marqueeResizeObserver.observe(marqueeGroup);
      }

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

          gsap.to(".hero-stage-wrap", {
            y: -68,
            scale: 0.965,
            ease: "none",
            scrollTrigger: {
              id: "hero-mouse-parallax",
              trigger: ".hero",
              start: "top top",
              end: "bottom 24%",
              scrub: 0.9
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

        processSteps.forEach((step, index) => {
          ScrollTrigger.create({
            id: `process-step-${index + 1}`,
            trigger: step,
            start: "top 58%",
            end: "bottom 42%",
            onEnter: () => setProcessStep(index),
            onEnterBack: () => setProcessStep(index),
            onLeaveBack: () => setProcessStep(Math.max(0, index - 1))
          });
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

        const caseTimeline = gsap.timeline({
          defaults: { ease: "none" },
          scrollTrigger: {
            trigger: ".case-section",
            start: "top 88%",
            end: "center 52%",
            scrub: 0.8
          }
        });

        caseTimeline
          .fromTo(
            ".case-video-card",
            {
              y: desktop ? 112 : 72,
              rotation: desktop ? 0.8 : 0,
              clipPath: "inset(0 0 16% 0)",
              autoAlpha: 0.36
            },
            { y: 0, rotation: 0, clipPath: "inset(0 0 0% 0)", autoAlpha: 1, duration: 0.68 },
            0
          )
          .fromTo(
            ".case-prompt, .case-outcome",
            { y: 16, autoAlpha: 0 },
            { y: 0, autoAlpha: 1, stagger: 0.08, duration: 0.34 },
            0.24
          )
          .fromTo(
            ".case-video-bar, .case-video-card figcaption",
            { y: 20, autoAlpha: 0 },
            { y: 0, autoAlpha: 1, stagger: 0.06, duration: 0.28 },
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

      return () => {
        marqueeResizeObserver?.disconnect();
        window.cancelAnimationFrame(marqueeResizeFrame);
      };
    }
  );
})();
