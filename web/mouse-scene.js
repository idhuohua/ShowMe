import * as THREE from "https://cdn.jsdelivr.net/npm/three@0.169.0/build/three.module.js";

const visual = document.querySelector("#mouseVisual");
const canvas = document.querySelector("#heroMouseCanvas");

if (visual && canvas) {
  const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)");
  const scene = new THREE.Scene();
  const camera = new THREE.OrthographicCamera(-3, 3, 3, -3, 0.1, 100);
  const renderer = new THREE.WebGLRenderer({
    canvas,
    alpha: true,
    antialias: true,
    powerPreference: "high-performance"
  });

  renderer.setClearColor(0x000000, 0);
  renderer.setPixelRatio(Math.min(window.devicePixelRatio, 1.8));
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;

  camera.position.set(4.6, 3.7, 6.8);
  camera.lookAt(0, 0.25, 0);

  const gradientMap = new THREE.DataTexture(
    new Uint8Array([32, 112, 196, 255]),
    4,
    1,
    THREE.RedFormat
  );
  gradientMap.needsUpdate = true;
  gradientMap.minFilter = THREE.NearestFilter;
  gradientMap.magFilter = THREE.NearestFilter;
  gradientMap.generateMipmaps = false;

  const paperMaterial = new THREE.MeshToonMaterial({
    color: 0xf7f6f0,
    gradientMap
  });
  const paperSideMaterial = new THREE.MeshToonMaterial({
    color: 0xd9d9d1,
    gradientMap
  });
  const inkMaterial = new THREE.MeshToonMaterial({
    color: 0x11110f,
    gradientMap
  });
  const graphiteMaterial = new THREE.MeshToonMaterial({
    color: 0x62625c,
    gradientMap
  });
  const outlineMaterial = new THREE.MeshBasicMaterial({
    color: 0x11110f,
    side: THREE.BackSide
  });

  scene.add(new THREE.HemisphereLight(0xffffff, 0xb8b8ae, 2.1));

  const keyLight = new THREE.DirectionalLight(0xffffff, 3.6);
  keyLight.position.set(-4.5, 7, 5.5);
  keyLight.castShadow = true;
  keyLight.shadow.mapSize.set(1024, 1024);
  keyLight.shadow.camera.left = -5;
  keyLight.shadow.camera.right = 5;
  keyLight.shadow.camera.top = 5;
  keyLight.shadow.camera.bottom = -5;
  keyLight.shadow.bias = -0.0008;
  scene.add(keyLight);

  const rimLight = new THREE.DirectionalLight(0xe7e7df, 1.4);
  rimLight.position.set(5, 2.5, -5);
  scene.add(rimLight);

  function createMouseShellGeometry() {
    const geometry = new THREE.SphereGeometry(1, 72, 48);
    const positions = geometry.attributes.position;

    for (let index = 0; index < positions.count; index += 1) {
      const x = positions.getX(index);
      const y = positions.getY(index);
      const z = positions.getZ(index);
      const frontness = (z + 1) * 0.5;
      const widthTaper = 1.06 - frontness * 0.2;
      const flattenedY = y < -0.27 ? -0.27 + (y + 0.27) * 0.16 : y;

      positions.setXYZ(
        index,
        x * 1.48 * widthTaper,
        flattenedY * 0.88 + 0.06 - frontness * 0.05,
        z * 2.12
      );
    }

    geometry.computeVertexNormals();
    geometry.computeBoundingSphere();
    return geometry;
  }

  function shellTop(z, x = 0) {
    const normalizedZ = THREE.MathUtils.clamp(z / 2.12, -0.98, 0.98);
    const frontness = (normalizedZ + 1) * 0.5;
    const halfWidth = 1.48 * (1.06 - frontness * 0.2);
    const radial = Math.max(
      0,
      1 - normalizedZ * normalizedZ - (x / halfWidth) * (x / halfWidth)
    );
    return Math.sqrt(radial) * 0.88 + 0.06 - frontness * 0.05;
  }

  function addOutlinedMesh(geometry, material, parent, outlineScale = 1.028) {
    const outline = new THREE.Mesh(geometry, outlineMaterial);
    outline.scale.setScalar(outlineScale);
    outline.castShadow = true;
    outline.receiveShadow = true;
    parent.add(outline);

    const mesh = new THREE.Mesh(geometry, material);
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    parent.add(mesh);
    return mesh;
  }

  function addTube(points, radius, material, parent, segments = 36) {
    const curve = new THREE.CatmullRomCurve3(points);
    const tube = new THREE.Mesh(
      new THREE.TubeGeometry(curve, segments, radius, 8, false),
      material
    );
    tube.castShadow = true;
    parent.add(tube);
    return tube;
  }

  const mouseRoot = new THREE.Group();
  mouseRoot.rotation.set(-0.035, -0.24, -0.055);
  mouseRoot.position.y = 0.18;
  scene.add(mouseRoot);

  const shellGeometry = createMouseShellGeometry();

  const lowerShell = new THREE.Group();
  lowerShell.scale.set(1.015, 0.86, 1.015);
  lowerShell.position.y = -0.08;
  addOutlinedMesh(shellGeometry, inkMaterial, lowerShell, 1.022);
  mouseRoot.add(lowerShell);

  const upperShell = new THREE.Group();
  upperShell.position.y = 0.08;
  addOutlinedMesh(shellGeometry, paperMaterial, upperShell, 1.022);
  mouseRoot.add(upperShell);

  const centerSeamPoints = [];
  for (let z = 2.01; z >= 0.63; z -= 0.11) {
    centerSeamPoints.push(new THREE.Vector3(0, shellTop(z) + 0.105, z));
  }
  addTube(centerSeamPoints, 0.025, inkMaterial, mouseRoot, 48);

  const buttonSeamPoints = [];
  for (let x = -1.04; x <= 1.04; x += 0.13) {
    const z = 0.56 + Math.abs(x) * 0.075;
    buttonSeamPoints.push(new THREE.Vector3(x, shellTop(z, x) + 0.105, z));
  }
  addTube(buttonSeamPoints, 0.022, inkMaterial, mouseRoot, 48);

  const wheelChannel = new THREE.Mesh(
    new THREE.CapsuleGeometry(0.17, 0.46, 8, 20),
    inkMaterial
  );
  wheelChannel.rotation.x = Math.PI / 2;
  wheelChannel.scale.set(1, 0.22, 1);
  wheelChannel.position.set(0, shellTop(0.32) + 0.105, 0.32);
  wheelChannel.castShadow = true;
  mouseRoot.add(wheelChannel);

  const wheelPivot = new THREE.Group();
  wheelPivot.position.set(0, shellTop(0.44) + 0.24, 0.44);
  wheelPivot.rotation.z = Math.PI / 2;
  mouseRoot.add(wheelPivot);

  const wheel = new THREE.Mesh(
    new THREE.CylinderGeometry(0.18, 0.18, 0.34, 28, 1),
    graphiteMaterial
  );
  wheel.castShadow = true;
  wheelPivot.add(wheel);

  [-0.12, 0, 0.12].forEach((position) => {
    const tread = new THREE.Mesh(
      new THREE.TorusGeometry(0.181, 0.012, 5, 28),
      inkMaterial
    );
    tread.rotation.x = Math.PI / 2;
    tread.position.y = position;
    wheelPivot.add(tread);
  });

  const sideButton = new THREE.Mesh(
    new THREE.CapsuleGeometry(0.055, 0.34, 6, 16),
    inkMaterial
  );
  sideButton.rotation.x = Math.PI / 2;
  sideButton.rotation.z = -0.12;
  sideButton.position.set(1.35, 0.13, -0.1);
  sideButton.castShadow = true;
  mouseRoot.add(sideButton);

  const markZ = -0.98;
  const markY = shellTop(markZ) + 0.105;
  addTube(
    [
      new THREE.Vector3(-0.24, markY - 0.01, markZ + 0.06),
      new THREE.Vector3(0, markY + 0.02, markZ - 0.14),
      new THREE.Vector3(0.24, markY - 0.01, markZ + 0.06)
    ],
    0.026,
    inkMaterial,
    mouseRoot,
    18
  );

  const floorRing = new THREE.Mesh(
    new THREE.RingGeometry(1.92, 1.95, 96),
    new THREE.MeshBasicMaterial({
      color: 0x6a6a64,
      transparent: true,
      opacity: 0.32,
      side: THREE.DoubleSide
    })
  );
  floorRing.rotation.x = -Math.PI / 2;
  floorRing.scale.y = 1.24;
  floorRing.position.y = -0.55;
  scene.add(floorRing);

  const shadow = new THREE.Mesh(
    new THREE.PlaneGeometry(10, 10),
    new THREE.ShadowMaterial({ color: 0x11110f, opacity: 0.19 })
  );
  shadow.rotation.x = -Math.PI / 2;
  shadow.position.y = -0.58;
  shadow.receiveShadow = true;
  scene.add(shadow);

  const interaction = {
    active: false,
    press: 0,
    targetX: -0.035,
    targetY: -0.24,
    pointerX: 0,
    pointerY: 0
  };

  function updatePointer(event) {
    const bounds = visual.getBoundingClientRect();
    interaction.pointerX = THREE.MathUtils.clamp(
      ((event.clientX - bounds.left) / bounds.width) * 2 - 1,
      -1,
      1
    );
    interaction.pointerY = THREE.MathUtils.clamp(
      ((event.clientY - bounds.top) / bounds.height) * 2 - 1,
      -1,
      1
    );
    interaction.targetY = -0.24 + interaction.pointerX * 0.28;
    interaction.targetX = -0.035 + interaction.pointerY * 0.12;
  }

  visual.addEventListener("pointerenter", (event) => {
    interaction.active = true;
    visual.classList.add("is-interactive");
    updatePointer(event);
  });

  visual.addEventListener("pointermove", updatePointer);

  visual.addEventListener("pointerleave", () => {
    interaction.active = false;
    interaction.press = 0;
    interaction.targetX = -0.035;
    interaction.targetY = -0.24;
    visual.classList.remove("is-interactive", "is-pressing");
  });

  visual.addEventListener("pointerdown", (event) => {
    interaction.press = 1;
    visual.classList.add("is-pressing");
    visual.setPointerCapture?.(event.pointerId);
  });

  function releasePointer(event) {
    interaction.press = 0;
    visual.classList.remove("is-pressing");
    if (event?.pointerId !== undefined && visual.hasPointerCapture?.(event.pointerId)) {
      visual.releasePointerCapture(event.pointerId);
    }
  }

  visual.addEventListener("pointerup", releasePointer);
  visual.addEventListener("pointercancel", releasePointer);

  function resize() {
    const width = Math.max(1, visual.clientWidth);
    const height = Math.max(1, visual.clientHeight);
    const aspect = width / height;
    const viewHeight = width < 520 ? 6.45 : 6.2;
    const viewWidth = viewHeight * aspect;

    camera.left = -viewWidth / 2;
    camera.right = viewWidth / 2;
    camera.top = viewHeight / 2;
    camera.bottom = -viewHeight / 2;
    camera.updateProjectionMatrix();
    renderer.setSize(width, height, false);
    render(performance.now());
  }

  let isVisible = true;
  let frame = 0;
  let lastTime = performance.now();

  function render(time) {
    const elapsed = time * 0.001;
    const delta = Math.min((time - lastTime) / 1000, 0.05);
    lastTime = time;
    const ease = 1 - Math.pow(0.001, delta);

    mouseRoot.rotation.x = THREE.MathUtils.lerp(
      mouseRoot.rotation.x,
      interaction.targetX,
      ease
    );
    mouseRoot.rotation.y = THREE.MathUtils.lerp(
      mouseRoot.rotation.y,
      interaction.targetY,
      ease
    );
    mouseRoot.rotation.z = THREE.MathUtils.lerp(
      mouseRoot.rotation.z,
      -0.055 - interaction.pointerX * 0.025,
      ease
    );
    mouseRoot.position.y =
      0.18 +
      (reduceMotion.matches ? 0 : Math.sin(elapsed * 1.35) * 0.055) -
      interaction.press * 0.055;
    wheel.rotation.y += interaction.press * delta * 8;

    renderer.render(scene, camera);
  }

  function animate(time) {
    if (!reduceMotion.matches && isVisible) render(time);
    frame = window.requestAnimationFrame(animate);
  }

  const resizeObserver = new ResizeObserver(resize);
  resizeObserver.observe(visual);

  const intersectionObserver = new IntersectionObserver(
    ([entry]) => {
      isVisible = entry.isIntersecting;
      if (isVisible && reduceMotion.matches) render(performance.now());
    },
    { rootMargin: "120px" }
  );
  intersectionObserver.observe(visual);

  reduceMotion.addEventListener?.("change", () => render(performance.now()));
  resize();
  render(performance.now());
  visual.classList.add("three-ready");
  frame = window.requestAnimationFrame(animate);

  window.addEventListener(
    "pagehide",
    (event) => {
      if (event.persisted) return;
      window.cancelAnimationFrame(frame);
      resizeObserver.disconnect();
      intersectionObserver.disconnect();
      renderer.dispose();
      shellGeometry.dispose();
      gradientMap.dispose();
    },
    { once: true }
  );
}
