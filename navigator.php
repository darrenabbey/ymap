<?php
        session_start();
        if(!isset($_SESSION['logged_on'])){
                ?> <script type="text/javascript"> parent.reload(); </script> <?php
        } else if ($_SESSION['logged_on'] == 0) {
                ?> <script type="text/javascript"> parent.reload(); </script> <?php
        } else {
                if(!isset($_SESSION['user'])){
                        $user = "";
                } else {
                        $user = $_SESSION['user'];
                }
        }
        if ($user == "") {   unset($_SESSION['logged_on']);   }
?>
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <title>YMAP2 — Chromosome CNV &amp; Annotation Navigator</title>
  <style>
    body {
      margin: 0;
      font-family: sans-serif;
      display: flex;
      flex-direction: column;
      height: 100vh;
      overflow: hidden;
      user-select: none;
    }
    #project-info {
      font-weight: bold;
      margin-right: auto;
      color: #333;
      font-size: 15px;
    }
    #viewer-hint {
      font-size: 12px;
      color: #6b7280;
    }
    button {
      padding: 6px 12px;
      cursor: pointer;
      font-size: 14px;
    }
    button:disabled {
      opacity: 0.45;
      cursor: not-allowed;
    }
    #viewport {
      flex: 1;
      width: 100%;
      height: 100%;
      overflow: hidden;
      background: #fff;
      display: flex;
      align-items: center;
      justify-content: center;
      cursor: grab;
      position: relative;
    }
    #viewport:active {
      cursor: grabbing;
    }
    #plot-obj {
      transform-origin: center center;
      width: 95vw;
      height: calc(100vh - 230px);
      pointer-events: none;
    }
    #svg-tooltip {
      position: fixed;
      display: none;
      background: rgba(20, 24, 31, 0.94);
      color: #fff;
      padding: 8px 12px;
      border-radius: 6px;
      font-size: 13px;
      line-height: 1.4;
      pointer-events: none;
      z-index: 1000;
      box-shadow: 0 4px 12px rgba(0, 0, 0, 0.25);
      max-width: 380px;
    }
    #svg-tooltip strong {
      display: block;
      color: #60a5fa;
      margin-bottom: 3px;
      font-size: 14px;
    }
    #controls {
      position: relative; /* Anchor for page-centered chromosome buttons */
      padding: 8px 14px;
      background: #f4f4f4;
      border-bottom: 1px solid #ddd;
      display: flex;
      flex-direction: row;
      align-items: center;
      gap: 14px;
      z-index: 10;
    }
    .chr-nav-center {
      position: absolute;
      left: 50%;
      transform: translateX(-50%);
      display: flex;
      align-items: center;
      gap: 8px;
    }
    #brand-logo {
      height: 210px;
      width: auto;
      display: block;
      object-fit: contain;
      flex-shrink: 0;
    }
    #header-content {
      display: flex;
      flex-direction: column;
      justify-content: center;
      gap: 8px;
      flex: 1;
      min-width: 0;
    }
    .header-row {
      display: flex;
      align-items: center;
      gap: 10px;
      width: 100%;
      flex-wrap: wrap;
    }
  </style>
</head>
<body>

  <div id="controls">
    <img id="brand-logo" src="images/YMAP2_Logo_1.png" alt="YMAP2">

    <div id="header-content" style="justify-content: space-between; height: 210px;">
      <!-- Row 1: Page Title + Help Button Adjacent -->
      <div class="header-row">
        <span style="font-size: 20px; font-weight: bold; color: #1e3a8a;">Chromosome CNV &amp; Annotation Navigator</span>
        <button id="btn-help" title="YMAP2 Navigator & Annotation Help">Help</button>
      </div>

      <!-- Row 2: Project & Chromosome Info -->
      <div class="header-row">
        <span id="project-info">Loading...</span>
      </div>

      <!-- Row 3: Empty spacer -->
      <div class="header-row" style="min-height: 31px;"></div>

      <!-- Row 4: Chr Nav Centered on Full Page -->
      <div class="header-row" style="min-height: 31px;">
        <div class="chr-nav-center">
          <button id="btn-prev-chr" title="Previous Chromosome">‹ Prev Chr</button>
          <button id="btn-next-chr" title="Next Chromosome">Next Chr ›</button>
        </div>
      </div>

      <!-- Row 5: View Controls Centered on Full Page -->
      <div class="header-row" style="min-height: 31px;">
        <div class="chr-nav-center">
          <button id="btn-zoom-in">Zoom In (+)</button>
          <button id="btn-zoom-out">Zoom Out (-)</button>
          <button id="btn-rotate">Rotate 90°</button>
          <button id="btn-reset">Reset</button>
        </div>
      </div>
    </div>
  </div>

  <dialog id="help-dialog" style="max-width: 480px; border: 1px solid #d1d5db; border-radius: 8px; padding: 20px; font-family: sans-serif; line-height: 1.5; color: #1f2937;">
    <!-- Inside <dialog id="help-dialog"> -->
    <div style="display: flex; align-items: center; gap: 10px; margin-bottom: 12px;">
      <img src="images/YMAP2_Logo_1.png" alt="YMAP2" style="height: 30px; width: auto;">
      <h3 style="margin: 0; color: #1e3a8a;">Chromosome CNV &amp; Annotation Navigator</h3>
    </div>
    <ul style="padding-left: 20px; margin-bottom: 16px;">
      <li><strong>Inspect Annotations:</strong> Hover over any black CNV bin to view genomic coordinates, estimated copy number, and overlapping genes (if GFF annotations were installed for genome). You may need to zoom in to be able to highlight specific CNV estimate bins.</li>
      <li><strong>Copy Bin Data:</strong> Click any highlighted bin to copy its coordinates, copy number, and gene list to your clipboard as tab-separated text.</li>
      <li><strong>Navigate Plot:</strong> Use the mouse wheel to zoom at the cursor, click-and-drag to pan, or click <strong>Rotate 90°</strong> for vertical orientation.</li>
      <li><strong>Keyboard Shortcuts:</strong> Use <code>[</code> / <code>]</code> for Prev/Next chromosome, <code>Arrow</code> keys to pan (<code>Shift</code> + Arrow for fast pan), <code>+</code> / <code>-</code> to zoom, <code>1</code>–<code>6</code> for preset zoom levels (<code>1×</code> to <code>32×</code>), <code>R</code> to rotate, <code>0</code> to reset, and <code>?</code> for help.</li>
    </ul>
    <button id="btn-close-help" style="float: right;">Close</button>
  </dialog>

  <div id="viewport">
    <object id="plot-obj" type="image/svg+xml"></object>
  </div>

  <div id="svg-tooltip"></div>

  <script>
    const helpDialog = document.getElementById('help-dialog');
    document.getElementById('btn-help').addEventListener('click', () => helpDialog.showModal());
    document.getElementById('btn-close-help').addEventListener('click', () => helpDialog.close());
    helpDialog.addEventListener('click', (e) => {
      if (e.target === helpDialog) helpDialog.close(); // Close when clicking backdrop
    });

    const urlParams        = new URLSearchParams(window.location.search);
    const USER_NAME        = "<?php echo $user; ?>";
    const PROJECT_NAME     = (urlParams.get('project') || "clade_4C/ID4727_293").trim().replace(/\/+$/, '');
    let   currentChrom     = (urlParams.get('chr')     || "").trim(); // Defaults to first chromosome in figure_definitions.txt if omitted
    const INITIAL_ROTATION = 0;

    const obj        = document.getElementById('plot-obj');
    const viewport   = document.getElementById('viewport');
    const infoLabel  = document.getElementById('project-info');
    const tooltip    = document.getElementById('svg-tooltip');
    const btnPrevChr = document.getElementById('btn-prev-chr');
    const btnNextChr = document.getElementById('btn-next-chr');

    let chromList    = [];
    let chromMeta    = {}; // Maps Label -> { chrNum, label, accName, size }
    let figVerSuffix = ""; // Holds e.g. ".v4" when figVer.txt > 0
    let scale        = 1;
    let panX         = 0;
    let panY         = 0;
    let angle        = INITIAL_ROTATION;
    let isDragging   = false;
    let startX       = 0;
    let startY       = 0;
    let downX        = 0;
    let downY        = 0;
    let hoveredEl    = null;
    let svgDoc       = null;
    const BASE_STROKE_WIDTH = 0.5;

    function getFigurePath(chromName) {
      return `users/${USER_NAME}/projects/${PROJECT_NAME}/fig.CNV-SNP-map.chr_${chromName}${figVerSuffix}.svg`;
    }

    function updateNavButtons() {
      const idx = chromList.indexOf(currentChrom);
      if (idx <= 0) {
        btnPrevChr.disabled = true;
        btnPrevChr.textContent = "‹ Prev Chr";
      } else {
        btnPrevChr.disabled = false;
        btnPrevChr.textContent = `‹ ${chromList[idx - 1]}`;
      }

      if (idx === -1 || idx >= chromList.length - 1) {
        btnNextChr.disabled = true;
        btnNextChr.textContent = "Next Chr ›";
      } else {
        btnNextChr.disabled = false;
        btnNextChr.textContent = `${chromList[idx + 1]} ›`;
      }
    }

    function updateTransform(smooth = false) {
      obj.style.transition = smooth ? 'transform 0.15s ease-out' : 'none';
      obj.style.transform = `translate(${panX}px, ${panY}px) scale(${scale}) rotate(${angle}deg)`;

      if (svgDoc && svgDoc.documentElement) {
        const adjustedStroke = BASE_STROKE_WIDTH / scale;
        svgDoc.documentElement.setAttribute('stroke-width', adjustedStroke);
      }
    }




    function setZoomPreset(targetScale) {
      const ratio = targetScale / scale;
      panX *= ratio;
      panY *= ratio;
      scale = targetScale;
      updateTransform(true);
    }





    function fitToScreen(smooth = true) {
      const vw = viewport.clientWidth;
      const vh = viewport.clientHeight;
      const isVertical = Math.abs(angle % 180) === 90;

      if (isVertical) {
        obj.style.width = `${vh * 0.95}px`;
        obj.style.height = `${vw * 0.95}px`;
      } else {
        obj.style.width = `${vw * 0.95}px`;
        obj.style.height = `${vh * 0.95}px`;
      }

      scale = 1;
      panX = 0;
      panY = 0;
      updateTransform(smooth);
    }




    function loadChromosome(chromName) {
      currentChrom = chromName;
      hoveredEl = null;
      tooltip.style.display = 'none';

      const figurePath = getFigurePath(chromName);
      const meta = chromMeta[chromName];
      const metaStr = meta && meta.size
        ? ` — ${meta.accName} (${meta.size.toLocaleString()} bp)`
        : '';

      const projectParts = PROJECT_NAME.split('/');
      const groupHtml = projectParts.length > 1
        ? `<div>Group: ${projectParts.slice(0, -1).join('/')}</div>`
        : '';
      const projectHtml = `<div>Project: ${projectParts.at(-1)}</div>`;
      const chromHtml   = `<div>Chromosome: ${chromName}${metaStr}</div>`;

      infoLabel.style.color = "#333";
      infoLabel.innerHTML = `${groupHtml}${projectHtml}${chromHtml}`;

      obj.data = figurePath;
      updateNavButtons();
    }





    function showFatalError(message) {
      infoLabel.style.color = "#b91c1c";
      infoLabel.textContent = message;
      obj.removeAttribute('data');

      // Disable navigation and view controls when no valid project is loaded
      ['btn-prev-chr', 'btn-next-chr', 'btn-zoom-in', 'btn-zoom-out', 'btn-rotate', 'btn-reset'].forEach(id => {
        const btn = document.getElementById(id);
        if (btn) btn.disabled = true;
      });
    }




    // Keyboard shortcuts for plot and chromosome navigation
    window.addEventListener('keydown', (e) => {
      // Ignore shortcuts if user is typing in an input/select or holding Ctrl/Cmd/Alt
      if (['INPUT', 'TEXTAREA', 'SELECT'].includes(document.activeElement.tagName)) return;
      if (e.ctrlKey || e.metaKey || e.altKey) return;

      const panStep = e.shiftKey ? 200 : 60;

      switch (e.key) {
        case '[':
        case 'PageUp':
          if (!btnPrevChr.disabled) {
            e.preventDefault();
            btnPrevChr.click();
          }
          break;
        case ']':
        case 'PageDown':
          if (!btnNextChr.disabled) {
            e.preventDefault();
            btnNextChr.click();
          }
          break;
        case 'ArrowLeft':
          e.preventDefault();
          panX += panStep;
          updateTransform(true);
          break;
        case 'ArrowRight':
          e.preventDefault();
          panX -= panStep;
          updateTransform(true);
          break;
        case 'ArrowUp':
          e.preventDefault();
          panY += panStep;
          updateTransform(true);
          break;
        case 'ArrowDown':
          e.preventDefault();
          panY -= panStep;
          updateTransform(true);
          break;
        case '+':
        case '=':
          e.preventDefault();
          scale *= 1.3;
          updateTransform(true);
          break;
        case '-':
        case '_':
          e.preventDefault();
          scale /= 1.3;
          updateTransform(true);
          break;
        case 'r':
        case 'R':
          e.preventDefault();
          angle = (angle - 90) % 360;
          fitToScreen(true);
          break;
        case '0':
          e.preventDefault();
          angle = INITIAL_ROTATION;
          fitToScreen(true);
          break;
        case '1':
          e.preventDefault();
          setZoomPreset(1);
          break;
        case '2':
          e.preventDefault();
          setZoomPreset(2);
          break;
        case '3':
          e.preventDefault();
          setZoomPreset(4);
          break;
        case '4':
          e.preventDefault();
          setZoomPreset(8);
          break;
        case '5':
          e.preventDefault();
          setZoomPreset(16);
          break;
        case '6':
          e.preventDefault();
          setZoomPreset(32);
          break;
        case '?':
        case 'h':
        case 'H':
          e.preventDefault();
          if (helpDialog.open) helpDialog.close();
          else helpDialog.showModal();
          break;
      }
    });






    async function initChromList() {
      // 1. Validate required URL parameters
      if (!USER_NAME || !PROJECT_NAME) {
        showFatalError("Missing required URL parameters. Please provide ?user=<username>&project=<project_name>.");
        return;
      }

      let genomeName = "";

      // 2. Verify project exists by fetching genome.txt
      try {
        const gResp = await fetch(`users/${USER_NAME}/projects/${PROJECT_NAME}/genome.txt`);
        if (gResp.ok) {
          genomeName = (await gResp.text()).trim();
        } else if (gResp.status === 404) {
          showFatalError(`Project not found: "${PROJECT_NAME}" under user "${USER_NAME}".`);
          return;
        } else {
          showFatalError(`Unable to load project "${PROJECT_NAME}" (HTTP ${gResp.status}).`);
          return;
        }
      } catch (e) {
        showFatalError(`Network or file-access error loading project "${PROJECT_NAME}". Ensure the viewer is served over HTTP.`);
        return;
      }

      if (!genomeName) {
        showFatalError(`Project "${PROJECT_NAME}" has an empty or invalid genome.txt file.`);
        return;
      }

      // Read figure version from figVer.txt if present (e.g., "4" -> ".v4")
      figVerSuffix = "";
      try {
        const verResp = await fetch(`users/${USER_NAME}/projects/${PROJECT_NAME}/figVer.txt`);
        if (verResp.ok) {
          const ver = (await verResp.text()).trim();
          if (ver && ver !== "0") {
            figVerSuffix = `.v${ver}`;
          }
        }
      } catch (e) { /* Ignore if figVer.txt is absent; use unversioned SVG */ }

      // 3. Check current user's genomes folder first, then the shared "default" user's genomes folder
      const candidateDirs = [
        `users/${USER_NAME}/genomes/${genomeName}`,
        `users/default/genomes/${genomeName}`
      ];

      for (const dir of candidateDirs) {
        try {
          const defResp = await fetch(`${dir}/figure_definitions.txt`);
          if (!defResp.ok) continue;

          const defText = await defResp.text();

          const sizeByChrNum = {};
          try {
            const sizeResp = await fetch(`${dir}/chromosome_sizes.txt`);
            if (sizeResp.ok) {
              const sizeText = await sizeResp.text();
              sizeText.split('\n').forEach(line => {
                const trimmed = line.trim();
                if (!trimmed || trimmed.startsWith('#')) return;
                const cols = trimmed.split(/\s+/);
                if (cols.length >= 2) {
                  sizeByChrNum[cols.at(0)] = parseInt(cols.at(1), 10);
                }
              });
            }
          } catch (e) {
            console.warn(`Could not fetch chromosome_sizes.txt from ${dir}:`, e);
          }

          const entries = defText.split('\n')
            .map(l => l.trim())
            .filter(l => l && !l.startsWith('#'))
            .map(l => {
              const cols = l.split(/\s+/);
              if (cols.length >= 9 && cols.at(1) === '1') {
                const chrNum  = cols.at(0).trim();
                const label   = cols.at(2).trim();
                const accName = cols.at(3).trim();
                const order   = parseInt(cols.at(8), 10) || 0;
                const size    = sizeByChrNum[chrNum] || null;
                return { chrNum, label, accName, order, size };
              }
              return null;
            })
            .filter(Boolean)
            .sort((a, b) => a.order - b.order);

          if (entries.length > 0) {
            chromList = entries.map(e => e.label);
            chromMeta = {};
            entries.forEach(e => { chromMeta[e.label] = e; });
            break;
          }
        } catch (e) {
          console.warn(`Failed to check ${dir}:`, e);
        }
      }



      if (chromList.length === 0) {
        showFatalError(`Genome definitions not found for "${genomeName}" under user "${USER_NAME}" or "default".`);
        return;
      }

      if (!chromList.includes(currentChrom)) {
        currentChrom = chromList.at(0);
      }

      loadChromosome(currentChrom);
    }







    btnPrevChr.addEventListener('click', () => {
      const idx = chromList.indexOf(currentChrom);
      if (idx > 0) loadChromosome(chromList[idx - 1]);
    });

    btnNextChr.addEventListener('click', () => {
      const idx = chromList.indexOf(currentChrom);
      if (idx !== -1 && idx < chromList.length - 1) loadChromosome(chromList[idx + 1]);
    });

    obj.addEventListener('load', () => {
      try {
        svgDoc = obj.contentDocument;
      } catch (err) {
        svgDoc = null;
      }
      if (svgDoc) {
        svgDoc.querySelectorAll('*').forEach((el) => {
          el.removeAttribute('stroke-width');
          el.style.removeProperty('stroke-width');
        });
        svgDoc.documentElement.setAttribute('stroke-width', BASE_STROKE_WIDTH);
      }
      fitToScreen(false);
    });

    obj.addEventListener('error', () => {
      infoLabel.style.color = "red";
      infoLabel.innerHTML = `
        <div>Error: Could not find figure at: ${getFigurePath(currentChrom)}</div><br>
        <div>Older datasets may need to be updated to use this feature.</div>
      `;
      btnPrevChr.disabled = true;
      btnNextChr.disabled = true;
    });

    window.addEventListener('resize', () => fitToScreen(false));

    document.getElementById('btn-zoom-in').addEventListener('click', () => {
      scale *= 1.3;
      updateTransform(true);
    });

    document.getElementById('btn-zoom-out').addEventListener('click', () => {
      scale /= 1.3;
      updateTransform(true);
    });

    document.getElementById('btn-rotate').addEventListener('click', () => {
      angle = (angle - 90) % 360;
      fitToScreen(true);
    });

    document.getElementById('btn-reset').addEventListener('click', () => {
      angle = INITIAL_ROTATION;
      fitToScreen(true);
    });

    viewport.addEventListener('wheel', (e) => {
      e.preventDefault();
      const rect = viewport.getBoundingClientRect();
      const cursorX = e.clientX - rect.left - rect.width / 2;
      const cursorY = e.clientY - rect.top - rect.height / 2;

      const zoomFactor = e.deltaY < 0 ? 1.15 : 1 / 1.15;
      panX = cursorX - (cursorX - panX) * zoomFactor;
      panY = cursorY - (cursorY - panY) * zoomFactor;
      scale *= zoomFactor;

      updateTransform(false);
    }, { passive: false });

    viewport.addEventListener('mousedown', (e) => {
      window.focus();
      isDragging = true;
      startX = e.clientX - panX;
      startY = e.clientY - panY;
      downX  = e.clientX;
      downY  = e.clientY;
    });

    function getAnnotatedElementAt(clientX, clientY) {
      if (!svgDoc) return null;
      const objRect = obj.getBoundingClientRect();
      const innerX = (clientX - objRect.left) / scale;
      const innerY = (clientY - objRect.top) / scale;
      const hit = svgDoc.elementFromPoint(innerX, innerY);
      return hit ? hit.closest('[data-title]') : null;
    }

    window.addEventListener('mousemove', (e) => {
      if (isDragging) {
        panX = e.clientX - startX;
        panY = e.clientY - startY;
        updateTransform(false);
        tooltip.style.display = 'none';
        return;
      }

      const target = getAnnotatedElementAt(e.clientX, e.clientY);

      if (target !== hoveredEl) {
        if (hoveredEl) {
          hoveredEl.setAttribute('fill', hoveredEl.dataset.origFill || '#000000');
        }
        hoveredEl = target;

        if (hoveredEl) {
          hoveredEl.dataset.origFill = hoveredEl.getAttribute('fill') || '#000000';
          hoveredEl.setAttribute('fill', '#f59e0b');
          viewport.style.cursor = 'pointer';

          const title  = hoveredEl.getAttribute('data-title') || '';
          const region = hoveredEl.getAttribute('data-region') || '';
          const cnv    = hoveredEl.getAttribute('data-cnv') || '';
          const genes  = hoveredEl.getAttribute('data-genes') || '';

          const geneListHtml = genes
            ? genes.split(' | ').map(item => `<div style="margin-top:2px;">• ${item}</div>`).join('')
            : '';

          tooltip.innerHTML = `
            <strong>${title}</strong>
            ${region ? `<div>${region}</div>` : ''}
            ${cnv ? `<div>${cnv}</div>` : ''}
            ${geneListHtml ? `<div style="margin-top:6px; border-top:1px solid #374151; padding-top:4px; color:#fde68a;"><b>Genes:</b>${geneListHtml}</div>` : ''}
            <div style="margin-top:6px; font-size:11px; color:#9ca3af;">Click bin to copy coordinates & data</div>
          `;
          tooltip.style.display = 'block';
        } else {
          viewport.style.cursor = 'grab';
          tooltip.style.display = 'none';
        }
      }

      if (hoveredEl) {
        tooltip.style.left = `${e.clientX + 14}px`;
        tooltip.style.top  = `${e.clientY + 14}px`;
      }
    });

    window.addEventListener('mouseup', (e) => {
      const wasClick = isDragging && Math.hypot(e.clientX - downX, e.clientY - downY) <= 5;
      isDragging = false;

      if (wasClick && hoveredEl) {
        const region = hoveredEl.getAttribute('data-region') || '';
        const cnv    = hoveredEl.getAttribute('data-cnv') || '';
        const genes  = hoveredEl.getAttribute('data-genes') || '';

        const cleanCoords = region.replace(/\s*\([^)]*\)/, '').replace(/:\s+/, ':').replace(/\s+-\s+/, '-');
        const copyParts = [cleanCoords, cnv];
        if (genes) copyParts.push(`Genes: ${genes}`);

        navigator.clipboard.writeText(copyParts.filter(Boolean).join('\t')).then(() => {
          const activeEl = hoveredEl;
          activeEl.setAttribute('fill', '#10b981');
          const prevHtml = tooltip.innerHTML;
          tooltip.innerHTML = `<div style="color:#34d399; font-weight:bold; margin-bottom:4px;">✓ Copied to clipboard!</div>${prevHtml}`;
          setTimeout(() => {
            if (hoveredEl === activeEl) {
              activeEl.setAttribute('fill', '#f59e0b');
            }
          }, 600);
        });
      }
    });

    window.focus();
    initChromList();
  </script>
</body>
</html>
