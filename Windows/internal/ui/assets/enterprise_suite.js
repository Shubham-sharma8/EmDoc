/* EmDoc Enterprise 2.0 — Complete Cross-Platform Parity & Governance Suite */
(function () {
  "use strict";

  let B = null; // window.EmDocBridge

  // =========================================================================
  // 1. Contextual Sub-Toolbar Controls (Edit, Annotate, Comments, Forms, Measure, Security)
  // =========================================================================
  function renderContextualBar(tab) {
    const box = document.getElementById("contextual-tool-controls");
    if (!box || !tab) return;
    box.innerHTML = "";

    const addBtn = (label, active, onClick, title = "") => {
      const b = document.createElement("button");
      b.className = "icon-btn" + (active ? " active" : "");
      b.textContent = label;
      if (title) b.title = title;
      b.onclick = onClick;
      box.appendChild(b);
    };

    const addColorAndStroke = () => {
      const clr = document.createElement("input");
      clr.type = "color";
      clr.value = tab.color || "#2563eb";
      clr.title = "Stroke / Fill Color";
      clr.style.cssText = "width:26px;height:26px;border:none;background:none;cursor:pointer;";
      clr.oninput = (e) => { tab.color = e.target.value; };
      box.appendChild(clr);

      const sw = document.createElement("select");
      sw.title = "Stroke Width";
      sw.style.cssText = "background:var(--bg);border:1px solid var(--border);border-radius:5px;padding:3px 5px;font-size:11px;";
      [1.5, 2.5, 4, 6, 9].forEach((v) => {
        const o = document.createElement("option");
        o.value = v;
        o.textContent = v + "px";
        if (Math.abs((tab.strokeWidth || 2.5) - v) < 0.3) o.selected = true;
        sw.appendChild(o);
      });
      sw.onchange = (e) => { tab.strokeWidth = parseFloat(e.target.value); };
      box.appendChild(sw);
    };

    if (tab.mode === "edit") {
      addBtn("Select / Move", tab.tool === "pointer", () => { tab.tool = "pointer"; renderContextualBar(tab); B.renderAllOverlays(tab); });
      addBtn("Edit PDF Text", tab.tool === "edit_existing", () => { tab.tool = "edit_existing"; renderContextualBar(tab); B.renderAllOverlays(tab); B.showToast("Click any dashed blue text block on the page to edit in-place"); });
      addBtn("＋ Text Box", tab.tool === "text", () => { tab.tool = "text"; tab.color = "#0f172a"; renderContextualBar(tab); });
      addBtn("＋ Image", false, () => openInsertImageFlow(tab));
      addBtn("Stamp", tab.tool === "stamp", () => openStampPickerModal(tab));
      addBtn("QR", false, () => B.openQrStampModal());
      addBtn("Header/Footer", false, () => openHeaderFooterModal(tab));
      addBtn("Watermark", false, () => B.openWatermarkModal());
      addBtn("Bates #", false, () => B.openBatesModal());
      addBtn("Overlay PDF", false, () => runOverlayPdfFlow(tab));
    } else if (tab.mode === "annotate") {
      addBtn("Pointer", tab.tool === "pointer", () => { tab.tool = "pointer"; renderContextualBar(tab); });
      addBtn("Highlight", tab.tool === "highlight", () => { tab.tool = "highlight"; tab.color = "#facc15"; renderContextualBar(tab); });
      addBtn("Underline", tab.tool === "underline", () => { tab.tool = "underline"; tab.color = "#10b981"; renderContextualBar(tab); });
      addBtn("Strike", tab.tool === "strikeout", () => { tab.tool = "strikeout"; tab.color = "#ef4444"; renderContextualBar(tab); });
      addBtn("Squiggly", tab.tool === "squiggly", () => { tab.tool = "squiggly"; tab.color = "#f97316"; renderContextualBar(tab); });
      addBtn("Pen", tab.tool === "pen", () => { tab.tool = "pen"; tab.color = "#ef4444"; renderContextualBar(tab); });
      addBtn("Eraser", tab.tool === "eraser", () => { tab.tool = "eraser"; renderContextualBar(tab); B.showToast("Click or drag across strokes/markups to erase"); });
      addBtn("Line", tab.tool === "line", () => { tab.tool = "line"; tab.color = "#3b82f6"; renderContextualBar(tab); });
      addBtn("Arrow", tab.tool === "arrow", () => { tab.tool = "arrow"; tab.color = "#2563eb"; renderContextualBar(tab); });
      addBtn("Rect", tab.tool === "rect", () => { tab.tool = "rect"; tab.color = "#3b82f6"; renderContextualBar(tab); });
      addBtn("Oval", tab.tool === "oval", () => { tab.tool = "oval"; tab.color = "#8b5cf6"; renderContextualBar(tab); });
      addBtn("Cloud", tab.tool === "cloud", () => { tab.tool = "cloud"; tab.color = "#dc2626"; renderContextualBar(tab); });
      addBtn("Sign", false, () => B.openSignatureModal());
      addColorAndStroke();
    } else if (tab.mode === "comments") {
      addBtn("Sticky Note", tab.tool === "note", () => { tab.tool = "note"; renderContextualBar(tab); });
      addBtn("Callout Arrow", tab.tool === "callout", () => { tab.tool = "callout"; renderContextualBar(tab); });
      addBtn("Pointer / Move", tab.tool === "pointer", () => { tab.tool = "pointer"; renderContextualBar(tab); });
      addBtn("Summarize", false, () => exportCommentSummary(tab));
      addBtn("Export JSON/XFDF", false, () => exportAnnotationsBundle(tab));
      addBtn("Import JSON", false, () => importAnnotationsBundle(tab));
    } else if (tab.mode === "forms") {
      addBtn("＋ Text", false, () => openAddFormFieldModal(tab, "text"));
      addBtn("☑ Check", false, () => openAddFormFieldModal(tab, "checkbox"));
      addBtn("◉ Radio", false, () => openAddFormFieldModal(tab, "radio"));
      addBtn("▾ Dropdown", false, () => openAddFormFieldModal(tab, "dropdown"));
      addBtn("📅 Date", false, () => openAddFormFieldModal(tab, "date"));
      addBtn("✍ Sign Field", false, () => openAddFormFieldModal(tab, "signature"));
      addBtn("Export CSV/JSON", false, () => exportFormDataModal(tab));
      addBtn("Reset Form", false, () => resetFormFields(tab));
      addBtn("Flatten", false, () => B.flattenAcroForms(tab));
    } else if (tab.mode === "measure") {
      addBtn("Drag Distance / Area Ruler", true, () => {});
      addBtn("Scale (" + B.App.measureScale.unit + ")", false, () => B.openMeasureScaleModal());
      addBtn("Export CSV", false, () => exportMeasurementsCsv(tab));
    } else if (tab.mode === "redact") {
      addBtn("Drag Redact", tab.tool === "redact", () => { tab.tool = "redact"; renderContextualBar(tab); });
      addBtn("Smart PII Redact…", false, () => openSmartPiiModal(tab));
      addBtn("Burn-In 220 DPI…", false, () => B.exportBurnedInRedactedCopy(tab));
      addBtn("Passwords & AES-256…", false, () => openPasswordStudioModal(tab));
      addBtn("X.509 Digital Sign…", false, () => openDigitalSignatureModal(tab));
      addBtn("Certified Copy", false, () => createCertifiedAuditCopy(tab));
      addBtn("Sanitize", false, () => B.sanitizeActivePdf());
    }
  }

  // =========================================================================
  // 2. Interactive Canvas Overlay Drawing & Hit-Testing Engine
  // =========================================================================
  function hitTestAnnotation(tab, pageIdx, pt) {
    const anns = tab.annotations.filter((a) => a.pageIndex === pageIdx && a.kind !== "ocr_text");
    for (let i = anns.length - 1; i >= 0; i--) {
      const a = anns[i];
      if (a.kind === "pen" && a.points) {
        if (a.points.some((q) => Math.hypot(q.x - pt.x, q.y - pt.y) < 0.022)) return a;
      } else if (a.kind === "line" || a.kind === "arrow") {
        const mx = ((a.x1 ?? a.x) + (a.x2 ?? a.x)) / 2;
        const my = ((a.y1 ?? a.y) + (a.y2 ?? a.y)) / 2;
        if (Math.hypot(mx - pt.x, my - pt.y) < 0.05) return a;
      } else {
        const ax = a.x || 0;
        const ay = a.y || 0;
        const aw = a.w || 0.2;
        const ah = a.h || 0.045;
        if (pt.x >= ax - 0.01 && pt.x <= ax + aw + 0.01 && pt.y >= ay - 0.01 && pt.y <= ay + ah + 0.01) {
          return a;
        }
      }
    }
    return null;
  }

  function attachOverlayEvents(tab, pageIdx, overlay) {
    let dragging = false;
    let movingAnn = null;
    let moveOffset = { dx: 0, dy: 0 };
    let startPt = null;
    let penPts = [];

    const normPt = (ev) => {
      const r = overlay.getBoundingClientRect();
      return {
        x: Math.max(0, Math.min(1, (ev.clientX - r.left) / r.width)),
        y: Math.max(0, Math.min(1, (ev.clientY - r.top) / r.height)),
      };
    };

    overlay.ondblclick = (ev) => {
      const p = normPt(ev);
      const hit = hitTestAnnotation(tab, pageIdx, p);
      if (hit && ["text", "text_replace", "note", "callout", "stamp"].includes(hit.kind)) {
        openEditAnnotationModal(tab, hit);
      }
    };

    overlay.onmousedown = (ev) => {
      tab.currentPage = pageIdx;
      document.getElementById("page-jump-input").value = pageIdx + 1;
      const p = normPt(ev);

      // 1. In-Place Existing PDF Text Block Click
      if (tab.mode === "edit" && tab.tool === "edit_existing") {
        const items = (tab.textItemsByPage && tab.textItemsByPage[pageIdx]) || [];
        const hitText = items.find((it) => p.x >= it.nx - 0.008 && p.x <= it.nx + it.nw + 0.015 && p.y >= it.ny - 0.008 && p.y <= it.ny + it.nh + 0.012);
        if (hitText) {
          openInPlaceTextBlockModal(tab, pageIdx, hitText);
        } else {
          openRichTextBoxModal(tab, pageIdx, p.x, p.y);
        }
        return;
      }

      // 2. Pointer Selection & Drag-Move
      if (tab.tool === "pointer" || tab.mode === "view") {
        const hit = hitTestAnnotation(tab, pageIdx, p);
        tab.selectedAnnId = hit ? hit.id : null;
        if (hit && tab.mode !== "view") {
          B.pushUndoSnapshot(tab, "Move Element");
          movingAnn = hit;
          moveOffset = { dx: p.x - (hit.x || 0), dy: p.y - (hit.y || 0) };
        }
        B.renderAllOverlays(tab);
        renderInspector();
        return;
      }

      // 3. Eraser Tool
      if (tab.mode === "annotate" && tab.tool === "eraser") {
        dragging = true;
        const victim = hitTestAnnotation(tab, pageIdx, p);
        if (victim) {
          B.pushUndoSnapshot(tab, "Erase Markup");
          tab.annotations = tab.annotations.filter((x) => x.id !== victim.id);
          B.renderAllOverlays(tab);
          renderInspector();
        }
        return;
      }

      // 4. Add Rich Text Box
      if (tab.mode === "edit" && tab.tool === "text") {
        openRichTextBoxModal(tab, pageIdx, p.x, p.y);
        return;
      }

      // 5. Place Stamp
      if (tab.mode === "edit" && tab.tool === "stamp") {
        B.pushUndoSnapshot(tab, "Add Stamp");
        tab.annotations.push({
          id: B.uid(),
          pageIndex: pageIdx,
          kind: "stamp",
          x: p.x,
          y: p.y,
          w: 0.24,
          h: 0.05,
          text: tab.stampLabel || "APPROVED",
          color: tab.color || "#16a34a",
        });
        B.renderAllOverlays(tab);
        renderInspector();
        return;
      }

      // 6. Sticky Note & Callout Comment
      if ((tab.mode === "comments" || tab.mode === "annotate") && (tab.tool === "note" || tab.tool === "callout")) {
        openNewCommentModal(tab, pageIdx, p.x, p.y, tab.tool);
        return;
      }

      // 7. Drag-to-draw shapes, highlights, measurements & redactions
      dragging = true;
      startPt = p;
      penPts = [p];
    };

    overlay.onmousemove = (ev) => {
      const cur = normPt(ev);
      const coordsEl = document.getElementById("status-coords");
      if (coordsEl) {
        coordsEl.textContent = `${(cur.x * 8.5).toFixed(2)}, ${(cur.y * 11.0).toFixed(2)} in`;
      }
      if (B.App.isLoupeOn) {
        updateLoupeMagnifier(ev, overlay.parentElement?.querySelector("canvas.pdf-render-canvas"));
      }
      if (movingAnn) {
        movingAnn.x = Math.max(0, Math.min(0.95, cur.x - moveOffset.dx));
        movingAnn.y = Math.max(0, Math.min(0.95, cur.y - moveOffset.dy));
        drawOverlayForPage(tab, pageIdx, overlay, null, null, null);
        return;
      }
      if (!dragging) return;
      if (tab.mode === "annotate" && tab.tool === "eraser") {
        const victim = hitTestAnnotation(tab, pageIdx, cur);
        if (victim) {
          tab.annotations = tab.annotations.filter((x) => x.id !== victim.id);
          drawOverlayForPage(tab, pageIdx, overlay, null, null, null);
        }
        return;
      }
      if (tab.mode === "annotate" && tab.tool === "pen") {
        penPts.push(cur);
      }
      drawOverlayForPage(tab, pageIdx, overlay, startPt, cur, penPts);
    };

    overlay.onmouseup = (ev) => {
      if (movingAnn) {
        movingAnn = null;
        B.renderAllOverlays(tab);
        return;
      }
      if (!dragging) return;
      dragging = false;
      if (tab.tool === "eraser") {
        renderInspector();
        return;
      }
      const endPt = normPt(ev);
      const minX = Math.min(startPt.x, endPt.x);
      const minY = Math.min(startPt.y, endPt.y);
      const w = Math.abs(endPt.x - startPt.x);
      const h = Math.abs(endPt.y - startPt.y);

      if (tab.mode === "measure" && Math.hypot(w, h) > 0.01) {
        const dxPt = (endPt.x - startPt.x) * 612;
        const dyPt = (endPt.y - startPt.y) * 792;
        const distPt = Math.hypot(dxPt, dyPt);
        const factor = (B.UNIT_FACTORS[B.App.measureScale.unit] || 1 / 72) * B.App.measureScale.ratio;
        const lin = distPt * factor;
        const area = Math.abs(dxPt) * Math.abs(dyPt) * factor * factor;
        const label = w > 0.04 && h > 0.04 ? `${lin.toFixed(2)} ${B.App.measureScale.unit} (${area.toFixed(2)} sq)` : `${lin.toFixed(2)} ${B.App.measureScale.unit}`;
        B.pushUndoSnapshot(tab, "Measurement");
        tab.measurements.push({ id: B.uid(), pageIndex: pageIdx, x1: startPt.x, y1: startPt.y, x2: endPt.x, y2: endPt.y, label });
        B.setStatus("Measured " + label);
      } else if (tab.mode === "redact" && w > 0.01 && h > 0.008) {
        B.pushUndoSnapshot(tab, "Redaction Box");
        tab.annotations.push({
          id: B.uid(),
          pageIndex: pageIdx,
          kind: "redact",
          x: minX,
          y: minY,
          w,
          h,
          color: "#000000",
          codeText: tab.exemptionCode || "[REDACTED]",
        });
      } else if (tab.mode === "annotate") {
        if (tab.tool === "pen" && penPts.length > 1) {
          B.pushUndoSnapshot(tab, "Pen Stroke");
          tab.annotations.push({ id: B.uid(), pageIndex: pageIdx, kind: "pen", points: penPts, color: tab.color, strokeWidth: tab.strokeWidth || 2.5, opacity: tab.opacity || 0.9 });
        } else if ((tab.tool === "line" || tab.tool === "arrow") && Math.hypot(w, h) > 0.012) {
          B.pushUndoSnapshot(tab, tab.tool === "arrow" ? "Arrow" : "Line");
          tab.annotations.push({ id: B.uid(), pageIndex: pageIdx, kind: tab.tool, x: minX, y: minY, w, h, x1: startPt.x, y1: startPt.y, x2: endPt.x, y2: endPt.y, color: tab.color, strokeWidth: tab.strokeWidth || 2.5 });
        } else if (["highlight", "underline", "strikeout", "squiggly", "rect", "oval", "cloud"].includes(tab.tool) && w > 0.01 && h > 0.005) {
          B.pushUndoSnapshot(tab, tab.tool);
          tab.annotations.push({ id: B.uid(), pageIndex: pageIdx, kind: tab.tool, x: minX, y: minY, w, h, color: tab.color, strokeWidth: tab.strokeWidth || 2.2 });
        }
      }
      B.renderAllOverlays(tab);
      renderInspector();
    };
  }

  function drawOverlayForPage(tab, pageIdx, canvas, dragStart, dragCur, draftPen) {
    const ctx = canvas.getContext("2d");
    const W = canvas.width;
    const H = canvas.height;
    ctx.clearRect(0, 0, W, H);

    // Show interactive existing text blocks when Edit PDF Text tool is active
    if (tab.mode === "edit" && tab.tool === "edit_existing") {
      const items = (tab.textItemsByPage && tab.textItemsByPage[pageIdx]) || [];
      ctx.save();
      ctx.strokeStyle = "rgba(37, 99, 235, 0.42)";
      ctx.fillStyle = "rgba(59, 130, 246, 0.05)";
      ctx.setLineDash([4, 3]);
      ctx.lineWidth = 1;
      items.forEach((it) => {
        ctx.fillRect(it.nx * W, it.ny * H, it.nw * W, it.nh * H);
        ctx.strokeRect(it.nx * W, it.ny * H, it.nw * W, it.nh * H);
      });
      ctx.restore();
    }

    // Committed annotations
    tab.annotations
      .filter((a) => a.pageIndex === pageIdx && a.kind !== "ocr_text")
      .forEach((a) => {
        const x = (a.x || 0) * W;
        const y = (a.y || 0) * H;
        const w = (a.w || 0.16) * W;
        const h = (a.h || 0.04) * H;
        ctx.save();

        if (a.kind === "highlight") {
          ctx.fillStyle = a.color || "#facc15";
          ctx.globalAlpha = 0.36;
          ctx.fillRect(x, y, w, h);
        } else if (a.kind === "underline") {
          ctx.strokeStyle = a.color || "#10b981";
          ctx.lineWidth = 2.2;
          ctx.beginPath(); ctx.moveTo(x, y + h); ctx.lineTo(x + w, y + h); ctx.stroke();
        } else if (a.kind === "strikeout") {
          ctx.strokeStyle = a.color || "#ef4444";
          ctx.lineWidth = 2.2;
          ctx.beginPath(); ctx.moveTo(x, y + h * 0.5); ctx.lineTo(x + w, y + h * 0.5); ctx.stroke();
        } else if (a.kind === "squiggly") {
          ctx.strokeStyle = a.color || "#f97316";
          ctx.lineWidth = 1.8;
          ctx.beginPath();
          for (let px = x; px < x + w; px += 6) {
            ctx.lineTo(px, y + h + ((Math.round(px / 6) % 2) * 3 - 1.5));
          }
          ctx.stroke();
        } else if (a.kind === "redact") {
          ctx.fillStyle = "#000000";
          ctx.fillRect(x, y, w, h);
          ctx.strokeStyle = "#ef4444";
          ctx.strokeRect(x, y, w, h);
          if (a.codeText) {
            ctx.fillStyle = "#ffffff";
            ctx.font = "bold 9.5px Consolas, monospace";
            ctx.fillText(String(a.codeText).slice(0, 24), x + 4, y + Math.min(h - 3, 12));
          }
        } else if (a.kind === "text_replace") {
          ctx.fillStyle = a.bgMask || "#ffffff";
          ctx.fillRect(x - 2, y - 2, w + 4, h + 4);
          ctx.strokeStyle = "rgba(37,99,235,0.35)";
          ctx.strokeRect(x - 2, y - 2, w + 4, h + 4);
          ctx.fillStyle = a.color || "#0f172a";
          const pxSz = Math.round((a.fontSize || 12) * (W / 612));
          ctx.font = `${a.fontItalic ? "italic " : ""}${a.fontBold ? "bold " : ""}${pxSz}px ${a.fontFamily || "Segoe UI"}, sans-serif`;
          ctx.fillText(a.text || "", x, y + pxSz * 0.92);
        } else if (a.kind === "rect") {
          ctx.strokeStyle = a.color || "#3b82f6";
          ctx.lineWidth = a.strokeWidth || 2.2;
          ctx.strokeRect(x, y, w, h);
        } else if (a.kind === "cloud") {
          ctx.strokeStyle = a.color || "#dc2626";
          ctx.lineWidth = a.strokeWidth || 2.2;
          ctx.setLineDash([8, 4]);
          ctx.strokeRect(x, y, w, h);
          ctx.setLineDash([]);
        } else if (a.kind === "oval") {
          ctx.strokeStyle = a.color || "#8b5cf6";
          ctx.lineWidth = a.strokeWidth || 2.2;
          ctx.beginPath();
          ctx.ellipse(x + w / 2, y + h / 2, Math.max(2, w / 2), Math.max(2, h / 2), 0, 0, Math.PI * 2);
          ctx.stroke();
        } else if (a.kind === "line" || a.kind === "arrow") {
          const sx = (a.x1 ?? a.x) * W;
          const sy = (a.y1 ?? a.y) * H;
          const ex = (a.x2 ?? a.x) * W;
          const ey = (a.y2 ?? a.y) * H;
          ctx.strokeStyle = a.color || "#2563eb";
          ctx.lineWidth = a.strokeWidth || 2.4;
          ctx.beginPath(); ctx.moveTo(sx, sy); ctx.lineTo(ex, ey); ctx.stroke();
          if (a.kind === "arrow") {
            const ang = Math.atan2(ey - sy, ex - sx);
            ctx.beginPath();
            ctx.moveTo(ex, ey);
            ctx.lineTo(ex - 11 * Math.cos(ang - 0.45), ey - 11 * Math.sin(ang - 0.45));
            ctx.moveTo(ex, ey);
            ctx.lineTo(ex - 11 * Math.cos(ang + 0.45), ey - 11 * Math.sin(ang + 0.45));
            ctx.stroke();
          }
        } else if (a.kind === "text" || a.kind === "signature") {
          ctx.fillStyle = a.color || "#111827";
          const pxSz = a.kind === "signature" ? 22 : Math.round((a.fontSize || 13) * (W / 612));
          ctx.font = a.kind === "signature" ? "italic bold 22px Georgia, serif" : `${a.fontItalic ? "italic " : ""}${a.fontBold ? "bold " : ""}${pxSz}px ${a.fontFamily || "Segoe UI"}, sans-serif`;
          ctx.fillText(a.text || "", x, y + pxSz);
        } else if (a.kind === "note" || a.kind === "callout") {
          if (a.kind === "callout") {
            ctx.strokeStyle = "#dc2626";
            ctx.lineWidth = 1.8;
            ctx.beginPath(); ctx.moveTo(x - 24, y + 36); ctx.lineTo(x, y + 14); ctx.stroke();
          }
          ctx.fillStyle = a.status === "accepted" ? "#dcfce7" : a.status === "rejected" ? "#fee2e2" : "#fef08a";
          ctx.strokeStyle = "#ca8a04";
          ctx.lineWidth = 1.2;
          ctx.fillRect(x, y, 185, 30);
          ctx.strokeRect(x, y, 185, 30);
          ctx.fillStyle = "#0f172a";
          ctx.font = "11px Segoe UI, sans-serif";
          ctx.fillText(`[${(a.status || "open").toUpperCase().slice(0, 4)}] ` + (a.text || "").slice(0, 21), x + 6, y + 19);
        } else if (a.kind === "stamp") {
          const txt = a.text || "APPROVED";
          const bw = Math.max(145, txt.length * 8.5 + 22);
          ctx.strokeStyle = a.color || "#16a34a";
          ctx.lineWidth = 2.4;
          ctx.strokeRect(x, y, bw, 34);
          ctx.fillStyle = a.color || "#16a34a";
          ctx.font = "bold 12.5px Consolas, monospace";
          ctx.fillText(txt, x + 10, y + 22);
        } else if (a.kind === "link") {
          ctx.strokeStyle = "#2563eb";
          ctx.setLineDash([4, 2]);
          ctx.strokeRect(x, y, w, h);
          ctx.setLineDash([]);
        } else if (a.kind === "pen" && a.points && a.points.length > 1) {
          ctx.strokeStyle = a.color || "#ef4444";
          ctx.lineWidth = a.strokeWidth || 2.5;
          ctx.beginPath();
          ctx.moveTo(a.points[0].x * W, a.points[0].y * H);
          for (let i = 1; i < a.points.length; i++) ctx.lineTo(a.points[i].x * W, a.points[i].y * H);
          ctx.stroke();
        } else if (a.kind === "image" && a.imgEl) {
          ctx.drawImage(a.imgEl, x, y, w, h);
        }

        if (tab.selectedAnnId === a.id) {
          ctx.strokeStyle = "#2563eb";
          ctx.lineWidth = 2;
          ctx.setLineDash([5, 3]);
          ctx.strokeRect(x - 4, y - 4, w + 8, h + 8);
        }
        ctx.restore();
      });

    // Measurements
    tab.measurements
      .filter((m) => m.pageIndex === pageIdx)
      .forEach((m) => {
        ctx.strokeStyle = "#ec4899";
        ctx.lineWidth = 2;
        ctx.beginPath();
        ctx.moveTo(m.x1 * W, m.y1 * H);
        ctx.lineTo(m.x2 * W, m.y2 * H);
        ctx.stroke();
        const mx = ((m.x1 + m.x2) / 2) * W;
        const my = ((m.y1 + m.y2) / 2) * H;
        const lw = Math.max(80, m.label.length * 6.5 + 12);
        ctx.fillStyle = "#ec4899";
        ctx.fillRect(mx - lw / 2, my - 18, lw, 18);
        ctx.fillStyle = "#ffffff";
        ctx.font = "bold 10px Consolas, monospace";
        ctx.fillText(m.label, mx - lw / 2 + 6, my - 5);
      });

    // Search Match Highlights
    B.App.searchState.matches.forEach((m, mIdx) => {
      if (m.pageIndex !== pageIdx || m.nx === undefined) return;
      const isCur = mIdx === B.App.searchState.currentIdx;
      ctx.fillStyle = isCur ? "rgba(249, 115, 22, 0.55)" : "rgba(250, 204, 21, 0.40)";
      ctx.strokeStyle = isCur ? "#ef4444" : "rgba(234, 179, 8, 0.9)";
      ctx.lineWidth = isCur ? 2 : 1;
      ctx.fillRect(m.nx * W, m.ny * H, m.nw * W, m.nh * H);
      ctx.strokeRect(m.nx * W, m.ny * H, m.nw * W, m.nh * H);
    });

    // Live Drag Preview
    if (dragStart && dragCur) {
      ctx.save();
      if (tab.mode === "annotate" && tab.tool === "pen" && draftPen && draftPen.length > 1) {
        ctx.strokeStyle = tab.color || "#ef4444";
        ctx.lineWidth = tab.strokeWidth || 2.5;
        ctx.beginPath();
        ctx.moveTo(draftPen[0].x * W, draftPen[0].y * H);
        for (let i = 1; i < draftPen.length; i++) ctx.lineTo(draftPen[i].x * W, draftPen[i].y * H);
        ctx.stroke();
      } else if (tab.mode === "measure" || tab.tool === "line" || tab.tool === "arrow") {
        ctx.strokeStyle = tab.mode === "measure" ? "#ec4899" : (tab.color || "#2563eb");
        ctx.lineWidth = 2;
        ctx.setLineDash([5, 3]);
        ctx.beginPath();
        ctx.moveTo(dragStart.x * W, dragStart.y * H);
        ctx.lineTo(dragCur.x * W, dragCur.y * H);
        ctx.stroke();
      } else {
        ctx.strokeStyle = tab.mode === "redact" ? "#ef4444" : (tab.color || "#3b82f6");
        ctx.lineWidth = 2;
        ctx.strokeRect(
          Math.min(dragStart.x, dragCur.x) * W,
          Math.min(dragStart.y, dragCur.y) * H,
          Math.abs(dragCur.x - dragStart.x) * W,
          Math.abs(dragCur.y - dragStart.y) * H
        );
      }
      ctx.restore();
    }
  }

  // =========================================================================
  // 3. In-Place Text Editing, Rich Text Box, Comments & Threaded Inspector
  // =========================================================================
  function openInPlaceTextBlockModal(tab, pageIdx, item) {
    B.showModal(
      `Edit PDF Text In-Place — Page ${pageIdx + 1}`,
      `
      <div class="field-row">
        <label>Replacement Text:</label>
        <input id="ip-text" value="${B.escapeHtml(item.str)}" />
      </div>
      <div style="display:grid;grid-template-columns:1fr 1fr 1fr;gap:8px;">
        <div class="field-row">
          <label>Font Family:</label>
          <select id="ip-font"><option>Helvetica</option><option>Times</option><option>Courier</option></select>
        </div>
        <div class="field-row">
          <label>Font Size (pt):</label>
          <input type="number" id="ip-size" value="${Math.max(9, Math.round(item.nh * 792 * 0.72))}" min="6" max="72" />
        </div>
        <div class="field-row">
          <label>Text Color:</label>
          <input type="color" id="ip-color" value="#0f172a" style="height:34px;" />
        </div>
      </div>
      <div style="display:flex;gap:14px;">
        <label><input type="checkbox" id="ip-bold" /> Bold</label>
        <label><input type="checkbox" id="ip-italic" /> Italic</label>
      </div>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Apply In-Place Edit",
          primary: true,
          onClick: (c) => {
            const newTxt = document.getElementById("ip-text").value;
            B.pushUndoSnapshot(tab, "In-Place Text Edit");
            tab.annotations.push({
              id: B.uid(),
              pageIndex: pageIdx,
              kind: "text_replace",
              x: item.nx,
              y: item.ny,
              w: Math.max(item.nw, newTxt.length * 0.011),
              h: item.nh,
              text: newTxt,
              fontFamily: document.getElementById("ip-font").value,
              fontSize: parseInt(document.getElementById("ip-size").value || "12", 10),
              fontBold: document.getElementById("ip-bold").checked,
              fontItalic: document.getElementById("ip-italic").checked,
              color: document.getElementById("ip-color").value,
              bgMask: "#ffffff",
            });
            item.str = newTxt;
            c();
            B.renderAllOverlays(tab);
            renderInspector();
          },
        },
      ]
    );
  }

  function openRichTextBoxModal(tab, pageIdx, nx, ny) {
    B.showModal(
      `Add Formatted Text Box — Page ${pageIdx + 1}`,
      `
      <div class="field-row"><label>Text Content:</label><input id="rt-text" placeholder="Type text…" /></div>
      <div style="display:grid;grid-template-columns:1fr 1fr 1fr;gap:8px;">
        <div class="field-row"><label>Font:</label><select id="rt-font"><option>Helvetica</option><option>Times</option><option>Courier</option></select></div>
        <div class="field-row"><label>Size (pt):</label><input type="number" id="rt-size" value="13" min="7" max="72" /></div>
        <div class="field-row"><label>Color:</label><input type="color" id="rt-color" value="#0f172a" style="height:34px;" /></div>
      </div>
      <div style="display:flex;gap:14px;">
        <label><input type="checkbox" id="rt-bold" /> Bold</label>
        <label><input type="checkbox" id="rt-italic" /> Italic</label>
      </div>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Place Text Box",
          primary: true,
          onClick: (c) => {
            const txt = document.getElementById("rt-text").value.trim();
            if (!txt) return c();
            B.pushUndoSnapshot(tab, "Add Text Box");
            tab.annotations.push({
              id: B.uid(),
              pageIndex: pageIdx,
              kind: "text",
              x: nx,
              y: ny,
              w: Math.max(0.18, txt.length * 0.012),
              h: 0.035,
              text: txt,
              fontFamily: document.getElementById("rt-font").value,
              fontSize: parseInt(document.getElementById("rt-size").value || "13", 10),
              fontBold: document.getElementById("rt-bold").checked,
              fontItalic: document.getElementById("rt-italic").checked,
              color: document.getElementById("rt-color").value,
            });
            c();
            B.renderAllOverlays(tab);
            renderInspector();
          },
        },
      ]
    );
    setTimeout(() => document.getElementById("rt-text")?.focus(), 30);
  }

  function openNewCommentModal(tab, pageIdx, nx, ny, kind) {
    B.showModal(
      kind === "callout" ? "Add Callout Review Box" : "Add Sticky Note Comment",
      `
      <div class="field-row"><label>Comment / Review Note:</label><textarea id="cm-text" rows="3" placeholder="Enter review feedback…"></textarea></div>
      <div class="field-row">
        <label>Initial Review Status:</label>
        <select id="cm-status">
          <option value="open">Open</option>
          <option value="accepted">Accepted</option>
          <option value="rejected">Rejected</option>
          <option value="completed">Completed</option>
        </select>
      </div>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Post Comment",
          primary: true,
          onClick: (c) => {
            const txt = document.getElementById("cm-text").value.trim();
            if (!txt) return c();
            B.pushUndoSnapshot(tab, "Add Comment");
            tab.annotations.push({
              id: B.uid(),
              pageIndex: pageIdx,
              kind,
              x: nx,
              y: ny,
              w: 0.28,
              h: 0.045,
              text: txt,
              author: B.App.persisted.authorName || "Reviewer",
              status: document.getElementById("cm-status").value,
              createdAt: new Date().toISOString(),
              replies: [],
            });
            c();
            B.renderAllOverlays(tab);
            renderInspector();
          },
        },
      ]
    );
    setTimeout(() => document.getElementById("cm-text")?.focus(), 30);
  }

  function openEditAnnotationModal(tab, ann) {
    const repliesHtml = (ann.replies || [])
      .map((r) => `<div style="padding:5px 8px;background:var(--bg);border-radius:5px;font-size:11px;"><strong>${B.escapeHtml(r.author)}:</strong> ${B.escapeHtml(r.text)}</div>`)
      .join("");
    B.showModal(
      `Edit ${ann.kind.toUpperCase()} — Page ${ann.pageIndex + 1}`,
      `
      <div class="field-row"><label>Content:</label><textarea id="ed-ann-txt" rows="2">${B.escapeHtml(ann.text || "")}</textarea></div>
      ${["note", "callout"].includes(ann.kind) ? `
        <div class="field-row">
          <label>Review Status:</label>
          <select id="ed-ann-status">
            <option value="open" ${ann.status === "open" ? "selected" : ""}>Open</option>
            <option value="accepted" ${ann.status === "accepted" ? "selected" : ""}>Accepted</option>
            <option value="rejected" ${ann.status === "rejected" ? "selected" : ""}>Rejected</option>
            <option value="completed" ${ann.status === "completed" ? "selected" : ""}>Completed</option>
          </select>
        </div>
        <div style="display:flex;flex-direction:column;gap:4px;">${repliesHtml}</div>
        <div style="display:flex;gap:6px;">
          <input id="ed-reply-in" placeholder="Add threaded reply…" style="flex:1;background:var(--bg);border:1px solid var(--border);border-radius:5px;padding:5px 8px;" />
          <button class="pill-btn" id="ed-reply-btn" type="button">Reply</button>
        </div>
      ` : ""}
      `,
      [
        {
          label: "Delete",
          danger: true,
          onClick: (c) => {
            B.pushUndoSnapshot(tab, "Delete Annotation");
            tab.annotations = tab.annotations.filter((x) => x.id !== ann.id);
            c();
            B.renderAllOverlays(tab);
            renderInspector();
          },
        },
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Save Changes",
          primary: true,
          onClick: (c) => {
            B.pushUndoSnapshot(tab, "Update Annotation");
            ann.text = document.getElementById("ed-ann-txt").value;
            const stEl = document.getElementById("ed-ann-status");
            if (stEl) ann.status = stEl.value;
            c();
            B.renderAllOverlays(tab);
            renderInspector();
          },
        },
      ]
    );
    const repBtn = document.getElementById("ed-reply-btn");
    if (repBtn) {
      repBtn.onclick = () => {
        const v = document.getElementById("ed-reply-in").value.trim();
        if (!v) return;
        ann.replies = ann.replies || [];
        ann.replies.push({ author: B.App.persisted.authorName || "Reviewer", text: v, at: new Date().toISOString() });
        openEditAnnotationModal(tab, ann);
      };
    }
  }

  function renderInspector() {
    const insp = document.getElementById("inspector-panel");
    const t = B.activeTab();
    if (!insp || !t) return;
    const visibleAnns = t.annotations.filter((a) => a.kind !== "ocr_text" && (B.App.commentFilter === "all" || a.status === B.App.commentFilter));
    insp.innerHTML = `
      <div style="display:flex;align-items:center;justify-content:space-between;">
        <strong style="font-size:11.5px;color:var(--muted);">BOOKMARKS (${t.bookmarks.length})</strong>
        <button class="icon-btn" id="bm-auto-btn" title="Auto-Generate Bookmarks from Headings" style="padding:2px 6px;font-size:10px;">Auto</button>
      </div>
      <div style="display:flex;gap:5px;">
        <input id="bm-title-in" placeholder="Bookmark Page ${t.currentPage + 1}…" style="flex:1;background:var(--bg);border:1px solid var(--border);border-radius:5px;padding:4px 7px;" />
        <button class="pill-btn" id="bm-add-btn">Add</button>
      </div>
      <div id="bm-list" style="display:flex;flex-direction:column;gap:4px;max-height:160px;overflow-y:auto;"></div>
      <hr style="border:none;border-top:1px solid var(--border);margin:6px 0;" />
      <div style="display:flex;align-items:center;justify-content:space-between;">
        <strong style="font-size:11.5px;color:var(--muted);">COMMENTS &amp; MARKUP (${visibleAnns.length})</strong>
        <select id="cm-filter-sel" style="background:var(--bg);border:1px solid var(--border);border-radius:4px;font-size:10px;padding:2px 4px;">
          <option value="all">All</option>
          <option value="open">Open</option>
          <option value="accepted">Accepted</option>
          <option value="rejected">Rejected</option>
          <option value="completed">Done</option>
        </select>
      </div>
      <div id="ann-list" style="display:flex;flex-direction:column;gap:5px;"></div>
    `;
    document.getElementById("cm-filter-sel").value = B.App.commentFilter || "all";
    document.getElementById("cm-filter-sel").onchange = (e) => { B.App.commentFilter = e.target.value; renderInspector(); };

    document.getElementById("bm-add-btn").onclick = () => {
      const val = document.getElementById("bm-title-in").value.trim() || "Page " + (t.currentPage + 1);
      B.pushUndoSnapshot(t, "Add Bookmark");
      t.bookmarks.push({ id: B.uid(), pageIndex: t.currentPage, title: val });
      renderInspector();
      B.renderThumbnails(t);
    };
    document.getElementById("bm-auto-btn").onclick = () => {
      B.pushUndoSnapshot(t, "Auto-Generate Bookmarks");
      (t.pageTexts || []).forEach((txt, idx) => {
        const firstLine = (txt || "").split("\n").map((s) => s.trim()).find((s) => s.length > 3 && s.length < 70);
        if (firstLine && !t.bookmarks.some((b) => b.pageIndex === idx)) {
          t.bookmarks.push({ id: B.uid(), pageIndex: idx, title: firstLine });
        }
      });
      renderInspector();
      B.renderThumbnails(t);
      B.showToast("Generated bookmarks from page headings");
    };

    const bmList = document.getElementById("bm-list");
    t.bookmarks.forEach((bm) => {
      const row = document.createElement("div");
      row.style.cssText = "display:flex;align-items:center;justify-content:space-between;padding:5px 7px;background:var(--panel-alt);border-radius:5px;cursor:pointer;font-size:11.5px;";
      row.innerHTML = `<span style="overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${B.escapeHtml(bm.title)} <small style="color:var(--muted);">p.${bm.pageIndex + 1}</small></span><span class="rm-bm" style="padding:0 4px;">✕</span>`;
      row.onclick = (ev) => {
        if (ev.target.classList.contains("rm-bm")) {
          t.bookmarks = t.bookmarks.filter((x) => x.id !== bm.id);
          renderInspector();
          B.renderThumbnails(t);
          return;
        }
        B.jumpToPage(bm.pageIndex);
      };
      bmList.appendChild(row);
    });

    const annList = document.getElementById("ann-list");
    visibleAnns.forEach((a) => {
      const row = document.createElement("div");
      row.style.cssText = "display:flex;flex-direction:column;gap:2px;padding:6px 8px;background:var(--panel-alt);border-radius:5px;font-size:11px;cursor:pointer;border:1px solid " + (t.selectedAnnId === a.id ? "var(--accent)" : "transparent");
      const repCount = (a.replies || []).length;
      row.innerHTML = `
        <div style="display:flex;justify-content:space-between;align-items:center;">
          <strong>[${B.escapeHtml(a.kind)}] p.${a.pageIndex + 1}${a.status ? " • " + B.escapeHtml(a.status) : ""}</strong>
          <span class="rm-ann" style="color:var(--danger);padding:0 4px;" title="Delete">✕</span>
        </div>
        <span style="color:var(--muted);">${B.escapeHtml((a.text || a.codeText || "Vector Markup").slice(0, 42))}${repCount ? ` (${repCount} replies)` : ""}</span>
      `;
      row.onclick = (ev) => {
        if (ev.target.classList.contains("rm-ann")) {
          B.pushUndoSnapshot(t, "Delete Markup");
          t.annotations = t.annotations.filter((x) => x.id !== a.id);
          B.renderAllOverlays(t);
          renderInspector();
          return;
        }
        t.selectedAnnId = a.id;
        B.jumpToPage(a.pageIndex);
        B.renderAllOverlays(t);
      };
      row.ondblclick = () => openEditAnnotationModal(t, a);
      annList.appendChild(row);
    });
  }

  // =========================================================================
  // 4. Stamp Library, Image Insert, Header/Footer, Overlay & Comment IO
  // =========================================================================
  function openStampPickerModal(tab) {
    const nowStr = new Date().toISOString().slice(0, 16).replace("T", " ");
    const author = B.App.persisted.authorName || "Authorized Reviewer";
    B.showModal(
      "Enterprise Stamp & Dynamic Seal Library",
      `
      <div class="field-row">
        <label>Select Standard or Dynamic Audit Stamp:</label>
        <select id="st-preset">
          <option value="APPROVED|#16a34a">APPROVED</option>
          <option value="CONFIDENTIAL|#dc2626">CONFIDENTIAL</option>
          <option value="FINAL|#2563eb">FINAL</option>
          <option value="DRAFT|#d97706">DRAFT</option>
          <option value="RECEIVED|#7c3aed">RECEIVED</option>
          <option value="VOID|#ef4444">VOID</option>
          <option value="SIGN HERE|#0284c7">SIGN HERE</option>
          <option value="APPROVED BY ${B.escapeHtml(author.toUpperCase())} • ${nowStr}|#15803d">Dynamic: APPROVED BY ${B.escapeHtml(author.toUpperCase())} • ${nowStr}</option>
          <option value="REVIEWED • ${nowStr}|#1d4ed8">Dynamic: REVIEWED • ${nowStr}</option>
        </select>
      </div>
      <div class="field-row"><label>Or Custom Stamp Text:</label><input id="st-custom" placeholder="Optional custom stamp label…" /></div>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Activate Stamp Tool",
          primary: true,
          onClick: (c) => {
            const custom = document.getElementById("st-custom").value.trim();
            const [lbl, col] = document.getElementById("st-preset").value.split("|");
            tab.stampLabel = custom || lbl;
            tab.color = col || "#16a34a";
            tab.tool = "stamp";
            c();
            renderContextualBar(tab);
            B.showToast(`Click anywhere on Page ${tab.currentPage + 1} to place "${tab.stampLabel}"`);
          },
        },
      ]
    );
  }

  function openInsertImageFlow(tab) {
    const inp = document.createElement("input");
    inp.type = "file";
    inp.accept = "image/png,image/jpeg";
    inp.onchange = () => {
      const f = inp.files?.[0];
      if (!f) return;
      const reader = new FileReader();
      reader.onload = () => {
        const img = new Image();
        img.onload = () => {
          B.pushUndoSnapshot(tab, "Insert Image");
          tab.annotations.push({
            id: B.uid(),
            pageIndex: tab.currentPage,
            kind: "image",
            x: 0.28,
            y: 0.28,
            w: 0.34,
            h: 0.24,
            dataUrl: reader.result,
            imgEl: img,
          });
          B.renderAllOverlays(tab);
          renderInspector();
        };
        img.src = reader.result;
      };
      reader.readAsDataURL(f);
    };
    inp.click();
  }

  function openHeaderFooterModal(tab) {
    B.showModal(
      "Running Header & Footer Studio",
      `
      <div class="field-row"><label>Top Header Text (optional):</label><input id="hf-header" placeholder="e.g. INTERNAL AUDIT — STRICTLY CONFIDENTIAL" /></div>
      <div class="field-row"><label>Bottom Footer Text (use %p for Page Number):</label><input id="hf-footer" value="Page %p" /></div>
      <div class="field-row"><label>Font Size (pt):</label><input type="number" id="hf-size" value="9" min="7" max="18" /></div>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Apply Header & Footer",
          primary: true,
          onClick: async (c) => {
            const hdr = document.getElementById("hf-header").value;
            const ftr = document.getElementById("hf-footer").value;
            const sz = parseInt(document.getElementById("hf-size").value || "9", 10);
            const diskPath = await B.ensureSyncedDiskPath(tab);
            const res = await B.api("/pdf/header-footer", { method: "POST", json: { path: diskPath, headerText: hdr, footerText: ftr, fontSize: sz } });
            c();
            if (res && res.ok && res.stagedPath) await reloadTabFromStaged(tab, res.stagedPath, "Applied running header & footer");
          },
        },
      ]
    );
  }

  async function runOverlayPdfFlow(tab) {
    const diskPath = await B.ensureSyncedDiskPath(tab);
    const res = await B.api("/pdf/overlay", { method: "POST", json: { basePath: diskPath, onTop: false } });
    if (res && res.ok && res.stagedPath) {
      await reloadTabFromStaged(tab, res.stagedPath, "Applied PDF letterhead / background overlay");
    }
  }

  async function reloadTabFromStaged(tab, stagedPath, msg) {
    B.pushUndoSnapshot(tab, msg, true);
    const resp = await fetch(`/api/file/bytes?path=${encodeURIComponent(stagedPath)}&token=${encodeURIComponent(B.TOKEN)}`);
    tab.bytes = new Uint8Array(await resp.arrayBuffer());
    tab._rev = (tab._rev || 1) + 1;
    tab.thumbCache?.clear();
    tab.annotations = [];
    tab.pdfJsDoc = await B.openPdfJsDoc(tab.bytes, tab.password);
    tab.pageCount = tab.pdfJsDoc.numPages;
    tab.currentPage = Math.min(tab.currentPage, tab.pageCount - 1);
    tab.isModified = true;
    B.extractAllPageTexts(tab);
    B.renderShell();
    B.showToast(msg);
  }

  async function exportCommentSummary(tab) {
    const lines = [`# Review & Comment Summary — ${tab.title}\n`];
    tab.annotations.filter((a) => a.kind !== "ocr_text").forEach((a, idx) => {
      lines.push(`### ${idx + 1}. [${a.kind.toUpperCase()}] Page ${a.pageIndex + 1} (${a.status || "open"}) — ${a.author || "Reviewer"}`);
      if (a.text) lines.push(a.text);
      (a.replies || []).forEach((r) => lines.push(`  - **${r.author}**: ${r.text}`));
      lines.push("");
    });
    await B.api("/export/write-text", {
      method: "POST",
      json: { defaultName: tab.title.replace(/\.pdf$/i, "") + "_Comments_Summary.md", ext: "md", filterLabel: "Markdown Summary (*.md)", content: lines.join("\n") },
    });
  }

  async function exportAnnotationsBundle(tab) {
    const bundle = JSON.stringify({ version: "2.0", title: tab.title, bookmarks: tab.bookmarks, annotations: tab.annotations, measurements: tab.measurements }, null, 2);
    await B.api("/export/write-text", {
      method: "POST",
      json: { defaultName: tab.title.replace(/\.pdf$/i, "") + "_Annotations.json", ext: "json", filterLabel: "EmDoc Annotations JSON (*.json)", content: bundle },
    });
  }

  function importAnnotationsBundle(tab) {
    const inp = document.createElement("input");
    inp.type = "file";
    inp.accept = ".json";
    inp.onchange = async () => {
      const f = inp.files?.[0];
      if (!f) return;
      try {
        const parsed = JSON.parse(await f.text());
        B.pushUndoSnapshot(tab, "Import Annotations JSON");
        if (Array.isArray(parsed.annotations)) tab.annotations.push(...parsed.annotations);
        if (Array.isArray(parsed.bookmarks)) tab.bookmarks.push(...parsed.bookmarks);
        if (Array.isArray(parsed.measurements)) tab.measurements.push(...parsed.measurements);
        B.renderAllOverlays(tab);
        renderInspector();
        B.renderThumbnails(tab);
        B.showToast("Imported annotations & bookmarks bundle");
      } catch (e) {
        B.showToast("Invalid JSON bundle: " + e.message);
      }
    };
    inp.click();
  }

  async function exportMeasurementsCsv(tab) {
    const rows = ["Index,Page,Measurement"];
    tab.measurements.forEach((m, i) => rows.push(`${i + 1},${m.pageIndex + 1},"${m.label}"`));
    await B.api("/export/write-text", {
      method: "POST",
      json: { defaultName: "Measurements.csv", ext: "csv", filterLabel: "CSV (*.csv)", content: rows.join("\n") },
    });
  }

  // =========================================================================
  // 5. Interactive Forms + CSV/JSON Data Export & Reset
  // =========================================================================
  function openAddFormFieldModal(tab, fieldType) {
    B.showModal(
      `Add Interactive ${fieldType.toUpperCase()} Form Field`,
      `
      <div class="field-row"><label>Field Name (Key):</label><input id="fm-name" value="${fieldType}_${Date.now().toString().slice(-4)}" /></div>
      ${fieldType === "dropdown" || fieldType === "radio" ? `<div class="field-row"><label>Options (comma-separated):</label><input id="fm-opts" value="Approved,Pending,Rejected" /></div>` : ""}
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Insert Form Widget",
          primary: true,
          onClick: async (c) => {
            const fname = document.getElementById("fm-name").value.trim() || "Field_" + Date.now();
            const optsRaw = document.getElementById("fm-opts")?.value || "Option 1,Option 2";
            c();
            await B.mutatePdfStructure(tab, async (doc) => {
              const form = doc.getForm();
              const uniqueName = B.ensureUniqueFormFieldName ? B.ensureUniqueFormFieldName(form, fname) : fname;
              const p = doc.getPage(tab.currentPage);
              const { height } = p.getSize();
              const yPos = Math.max(80, height - 150 - (form.getFields().length % 7) * 36);
              if (fieldType === "checkbox") {
                form.createCheckBox(uniqueName).addToPage(p, { x: 72, y: yPos, width: 18, height: 18 });
              } else if (fieldType === "dropdown") {
                const dd = form.createDropdown(uniqueName);
                const opts = optsRaw.split(",").map((s) => s.trim()).filter(Boolean);
                dd.addOptions(opts);
                if (opts[0]) dd.select(opts[0]);
                dd.addToPage(p, { x: 72, y: yPos, width: 200, height: 24 });
              } else if (fieldType === "radio") {
                const rg = form.createRadioGroup(uniqueName);
                optsRaw.split(",").map((s) => s.trim()).filter(Boolean).forEach((opt, i) => {
                  rg.addOptionToPage(opt, p, { x: 72 + i * 90, y: yPos, width: 16, height: 16 });
                });
              } else {
                const tf = form.createTextField(uniqueName);
                tf.setText(fieldType === "date" ? new Date().toISOString().slice(0, 10) : fieldType === "signature" ? "Sign Here" : "");
                tf.addToPage(p, { x: 72, y: yPos, width: 210, height: fieldType === "signature" ? 34 : 24 });
              }
            }, `Added ${fieldType} widget "${fname}"`);
          },
        },
      ]
    );
  }

  async function exportFormDataModal(tab) {
    const doc = await PDFLib.PDFDocument.load(tab.bytes, { ignoreEncryption: true });
    const fields = doc.getForm().getFields();
    const data = fields.map((f) => {
      let val = "";
      try { if (f.getText) val = f.getText() || ""; else if (f.isChecked) val = String(f.isChecked()); else if (f.getSelected) val = (f.getSelected() || []).join(";"); } catch (_) {}
      return { name: f.getName(), type: f.constructor.name, value: val };
    });
    const csv = ["FieldName,Type,Value", ...data.map((d) => `"${d.name}","${d.type}","${String(d.value).replace(/"/g, '""')}"`)].join("\n");
    await B.api("/export/write-text", {
      method: "POST",
      json: { defaultName: tab.title.replace(/\.pdf$/i, "") + "_FormData.csv", ext: "csv", filterLabel: "CSV Spreadsheet (*.csv)", content: csv },
    });
    B.showToast(`Exported ${data.length} form field(s) to CSV`);
  }

  async function resetFormFields(tab) {
    await B.mutatePdfStructure(tab, async (doc) => {
      doc.getForm().getFields().forEach((f) => {
        try { if (f.setText) f.setText(""); if (f.uncheck) f.uncheck(); } catch (_) {}
      });
    }, "Cleared all interactive form fields");
  }

  // =========================================================================
  // 6. Offline Multi-Language Neural OCR (Tesseract.js WASM + Local LSTM Weights)
  // =========================================================================
  function openOfflineOcrModal() {
    const t = B.activeTab();
    if (!t) return B.showToast("Open a scanned PDF first to run Offline Neural OCR");
    B.showModal(
      "Offline Neural OCR Engine (Zero Cloud • Bundled LSTM Models)",
      `
      <p style="font-size:12px;color:var(--muted);">Recognize text from scanned pages completely offline using bundled WebAssembly SIMD + LSTM neural models and embed a searchable text layer.</p>
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:10px;">
        <div class="field-row">
          <label>Document Language Model:</label>
          <select id="ocr-lang">
            <option value="eng">English (High-Precision LSTM)</option>
            <option value="deu">German (Deutsch)</option>
            <option value="fra">French (Français)</option>
            <option value="spa">Spanish (Español)</option>
          </select>
        </div>
        <div class="field-row">
          <label>Target Scope:</label>
          <select id="ocr-scope">
            <option value="current">Current Page (Page ${t.currentPage + 1})</option>
            <option value="all">All Pages (${t.pageCount} pages)</option>
          </select>
        </div>
      </div>
      <div id="ocr-progress-box" class="hidden" style="padding:10px;background:var(--bg);border-radius:7px;font-size:12px;">
        <div id="ocr-status-txt">Initializing local WASM OCR worker…</div>
      </div>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Run Offline OCR & Make Searchable",
          primary: true,
          onClick: async (close) => {
            const lang = document.getElementById("ocr-lang").value;
            const scope = document.getElementById("ocr-scope").value;
            const progBox = document.getElementById("ocr-progress-box");
            const statusTxt = document.getElementById("ocr-status-txt");
            progBox.classList.remove("hidden");

            try {
              const worker = await Tesseract.createWorker(lang, 1, {
                workerPath: "/vendor/ocr/worker.min.js",
                corePath: "/vendor/ocr",
                langPath: "/vendor/ocr/lang",
                gzip: true,
                logger: (m) => {
                  if (statusTxt && m.status) {
                    statusTxt.textContent = `${m.status} (${Math.round((m.progress || 0) * 100)}%)`;
                  }
                },
              });

              const indices = scope === "all" ? Array.from({ length: t.pageCount }, (_, i) => i) : [t.currentPage];
              B.pushUndoSnapshot(t, "Offline Neural OCR");

              for (const pIdx of indices) {
                statusTxt.textContent = `Recognizing Page ${pIdx + 1} of ${t.pageCount}…`;
                const p = await t.pdfJsDoc.getPage(pIdx + 1);
                const vp = p.getViewport({ scale: 2.0 });
                const c = document.createElement("canvas");
                c.width = Math.round(vp.width);
                c.height = Math.round(vp.height);
                await p.render({ canvasContext: c.getContext("2d"), viewport: vp }).promise;
                const { data } = await worker.recognize(c);
                t.pageTexts[pIdx] = data.text || "";
                (data.lines || []).forEach((ln) => {
                  if (ln.text && ln.text.trim() && ln.bbox) {
                    t.annotations.push({
                      id: B.uid(),
                      pageIndex: pIdx,
                      kind: "ocr_text",
                      x: ln.bbox.x0 / c.width,
                      y: ln.bbox.y0 / c.height,
                      w: (ln.bbox.x1 - ln.bbox.x0) / c.width,
                      h: (ln.bbox.y1 - ln.bbox.y0) / c.height,
                      text: ln.text.trim(),
                    });
                  }
                });
              }

              await worker.terminate();
              close();
              B.showToast(`Offline OCR complete on ${indices.length} page(s) — PDF is now searchable!`);
            } catch (err) {
              statusTxt.textContent = "OCR error: " + err.message;
            }
          },
        },
      ]
    );
  }

  // =========================================================================
  // 7. Multi-Format Office, Image & Archival Export Studio
  // =========================================================================
  function openExportStudioModal() {
    const t = B.activeTab();
    if (!t) return B.showToast("Open a PDF document first to export");
    B.showModal(
      "Convert & Export PDF Studio (100% Offline)",
      `
      <div class="field-row">
        <label>Target Export Format:</label>
        <select id="exp-fmt">
          <option value="docx">Microsoft Word Document (.docx)</option>
          <option value="xlsx">Microsoft Excel Workbook (.xlsx — Auto Table Columns)</option>
          <option value="pptx">Microsoft PowerPoint Presentation (.pptx)</option>
          <option value="md">Clean De-Hyphenated Markdown (.md)</option>
          <option value="html">Standalone HTML5 Web Document (.html)</option>
          <option value="rtf">Rich Text Format (.rtf)</option>
          <option value="csv">Comma-Separated Values (.csv)</option>
          <option value="txt">Plain Unicode Text (.txt)</option>
          <option value="png_zip">All Pages as High-DPI PNG Archive (.zip)</option>
          <option value="extract_imgs">Extract All Embedded Images to Folder</option>
          <option value="grayscale_pdf">Save Grayscale Archival PDF (.pdf)</option>
        </select>
      </div>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Export Now…",
          primary: true,
          onClick: async (close) => {
            const fmt = document.getElementById("exp-fmt").value;
            close();
            if (fmt === "extract_imgs") {
              const dp = await B.ensureSyncedDiskPath(t);
              const r = await B.api("/pdf/extract-images", { method: "POST", json: { path: dp } });
              if (r && r.ok) B.showToast("Extracted embedded images to " + r.outDir);
              return;
            }
            if (fmt === "png_zip" && window.JSZip) {
              B.showToast("Rendering pages to PNG ZIP archive…");
              const zip = new JSZip();
              for (let i = 1; i <= t.pageCount; i++) {
                const p = await t.pdfJsDoc.getPage(i);
                const vp = p.getViewport({ scale: 2.0 });
                const c = document.createElement("canvas");
                c.width = Math.round(vp.width); c.height = Math.round(vp.height);
                await p.render({ canvasContext: c.getContext("2d"), viewport: vp }).promise;
                const b64 = c.toDataURL("image/png").split(",")[1];
                zip.file(`Page_${String(i).padStart(3, "0")}.png`, b64, { base64: true });
              }
              const blob = await zip.generateAsync({ type: "uint8array" });
              await fetch(`/api/file/save-bytes?saveAs=1&defaultName=${encodeURIComponent(t.title.replace(/\.pdf$/i, "") + "_Pages.zip")}&token=${encodeURIComponent(B.TOKEN)}`, {
                method: "POST",
                body: blob,
              });
              B.showToast("Exported all pages as PNG ZIP archive");
              return;
            }
            if (fmt === "grayscale_pdf") {
              B.openEnhanceScanModal();
              return;
            }
            const res = await B.api("/export/office", {
              method: "POST",
              json: { format: fmt, title: t.title, pageTexts: t.pageTexts },
            });
            if (res && res.ok) B.showToast("Exported to " + res.path);
          },
        },
      ]
    );
  }

  // =========================================================================
  // 8. Passwords, Strength Meter, Change/Unlock, X.509 Signatures & Smart PII
  // =========================================================================
  function scorePassword(pw) {
    let s = 0;
    if (pw.length >= 8) s += 25;
    if (pw.length >= 14) s += 25;
    if (/[A-Z]/.test(pw) && /[a-z]/.test(pw)) s += 20;
    if (/\d/.test(pw)) s += 15;
    if (/[^A-Za-z0-9]/.test(pw)) s += 15;
    return Math.min(100, s);
  }

  function openPasswordStudioModal(tab) {
    if (!tab) return;
    B.showModal(
      "Enterprise Password, AES-256 & Permissions Studio",
      `
      <div class="modal-tabs">
        <button class="active" data-ptab="protect">Protect (AES-256)</button>
        <button data-ptab="change">Change Password</button>
        <button data-ptab="unlock">Remove Password</button>
      </div>
      <div id="pw-tab-body" style="display:flex;flex-direction:column;gap:10px;margin-top:6px;"></div>
      `,
      [{ label: "Close", onClick: (c) => c() }]
    );

    const drawTab = (mode) => {
      document.querySelectorAll(".modal-tabs button").forEach((b) => b.classList.toggle("active", b.dataset.ptab === mode));
      const body = document.getElementById("pw-tab-body");
      if (mode === "protect") {
        body.innerHTML = `
          <div class="field-row">
            <label>Document Open Password (User):</label>
            <div style="display:flex;gap:6px;">
              <input type="text" id="pw-user" placeholder="Strong password…" style="flex:1;" />
              <button class="pill-btn" id="pw-gen-btn" type="button">Generate 16-Char</button>
            </div>
          </div>
          <div class="strength-meter"><div id="pw-bar" style="width:0%;background:#ef4444;"></div></div>
          <div class="field-row"><label>Permissions / Owner Password (optional):</label><input type="password" id="pw-owner" placeholder="Defaults to User password if blank" /></div>
          <label><input type="checkbox" id="pw-print" checked /> Allow High-Resolution Printing</label>
          <label><input type="checkbox" id="pw-copy" /> Allow Text &amp; Graphics Copying</label>
          <label><input type="checkbox" id="pw-mod" /> Allow Modifying / Annotating</label>
          <button class="primary-btn" id="pw-run-enc">Encrypt with FIPS AES-256 &amp; Save Copy…</button>
        `;
        const uIn = document.getElementById("pw-user");
        const bar = document.getElementById("pw-bar");
        const upd = () => {
          const sc = scorePassword(uIn.value);
          bar.style.width = sc + "%";
          bar.style.background = sc >= 75 ? "#10b981" : sc >= 45 ? "#f59e0b" : "#ef4444";
        };
        uIn.oninput = upd;
        document.getElementById("pw-gen-btn").onclick = async () => {
          const r = await B.api("/pdf/generate-password");
          if (r && r.password) { uIn.value = r.password; navigator.clipboard?.writeText(r.password); upd(); B.showToast("Generated & copied strong password"); }
        };
        document.getElementById("pw-run-enc").onclick = async () => {
          if (!uIn.value) return B.showToast("Enter a password first");
          const dp = await B.ensureSyncedDiskPath(tab);
          const r = await B.api("/pdf/encrypt", {
            method: "POST",
            json: {
              path: dp,
              password: uIn.value,
              ownerPassword: document.getElementById("pw-owner").value,
              keyBits: 256,
              allowPrint: document.getElementById("pw-print").checked,
              allowCopy: document.getElementById("pw-copy").checked,
              allowModify: document.getElementById("pw-mod").checked,
            },
          });
          B.closeModal();
          if (r && r.ok) B.showToast("Saved AES-256 Protected PDF → " + r.path);
        };
      } else if (mode === "change") {
        body.innerHTML = `
          <div class="field-row"><label>Current Password:</label><input type="password" id="cp-old" value="${B.escapeHtml(tab.password || "")}" /></div>
          <div class="field-row"><label>New Password:</label><input type="password" id="cp-new" /></div>
          <button class="primary-btn" id="cp-submit">Update Password &amp; Save…</button>
        `;
        document.getElementById("cp-submit").onclick = async () => {
          const dp = await B.ensureSyncedDiskPath(tab);
          const r = await B.api("/pdf/change-password", {
            method: "POST",
            json: { path: dp, oldPassword: document.getElementById("cp-old").value, newPassword: document.getElementById("cp-new").value, allowPrint: true, allowCopy: true },
          });
          B.closeModal();
          if (r && r.ok) B.showToast("Updated PDF password → " + r.path);
        };
      } else {
        body.innerHTML = `
          <p style="font-size:12px;color:var(--muted);">Verify the current password and save a decrypted copy with encryption removed.</p>
          <div class="field-row"><label>Current Password:</label><input type="password" id="ul-pw" value="${B.escapeHtml(tab.password || "")}" /></div>
          <button class="primary-btn" id="ul-submit">Unlock &amp; Save Unprotected Copy…</button>
        `;
        document.getElementById("ul-submit").onclick = async () => {
          const dp = await B.ensureSyncedDiskPath(tab);
          const r = await B.api("/pdf/decrypt", { method: "POST", json: { path: dp, password: document.getElementById("ul-pw").value } });
          B.closeModal();
          if (r && r.ok) B.showToast("Saved unlocked PDF → " + r.path);
        };
      }
    };
    document.querySelectorAll(".modal-tabs button").forEach((b) => { b.onclick = () => drawTab(b.dataset.ptab); });
    drawTab("protect");
  }

  async function openDigitalSignatureModal(tab) {
    if (!tab) return;
    const dp = await B.ensureSyncedDiskPath(tab);
    const verRes = await B.api("/pdf/verify-signatures", { method: "POST", json: { path: dp, password: tab.password || "" } });
    const sigs = verRes?.signatures || [];
    const sigRows = sigs.map((s) => `
      <div style="padding:8px;background:var(--bg);border-radius:6px;font-size:11.5px;border-left:3px solid ${s.isValid ? "#10b981" : "#ef4444"};">
        <strong>${s.isValid ? "✓ VALID" : "✕ INVALID"} — ${B.escapeHtml(s.signerName)} (${B.escapeHtml(s.organization || "")})</strong>
        <div style="color:var(--muted);font-size:10.5px;">${B.escapeHtml(s.algorithm)} • ${B.escapeHtml(s.signedAtISO || "")} • ${B.escapeHtml(s.reason || "")}</div>
        <div style="font-family:Consolas,monospace;font-size:10px;color:var(--muted);">${B.escapeHtml(s.verificationNotes || "")}</div>
      </div>
    `).join("");

    B.showModal(
      "Cryptographic Digital Signatures (X.509 / ECDSA-P256 / PKCS#7)",
      `
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;">
        <div class="field-row"><label>Signer Common Name:</label><input id="ds-name" value="${B.escapeHtml(B.App.persisted.authorName || "Authorized Signatory")}" /></div>
        <div class="field-row"><label>Organization:</label><input id="ds-org" value="Enterprise Operations" /></div>
        <div class="field-row"><label>Email:</label><input id="ds-email" value="compliance@enterprise.local" /></div>
        <div class="field-row"><label>Location:</label><input id="ds-loc" value="Corporate HQ" /></div>
      </div>
      <div class="field-row">
        <label>Signing Reason:</label>
        <select id="ds-reason">
          <option>I approve this document</option>
          <option>Reviewed &amp; Audited by Legal / Finance</option>
          <option>Certified True Original Copy</option>
        </select>
      </div>
      <label><input type="checkbox" id="ds-seal" checked /> Stamp visible cryptographic seal on Page ${tab.currentPage + 1}</label>
      <hr style="border:none;border-top:1px solid var(--border);" />
      <strong style="font-size:11.5px;color:var(--muted);">VERIFIED SIGNATURES ON THIS DOCUMENT (${sigs.length})</strong>
      <div style="display:flex;flex-direction:column;gap:6px;max-height:130px;overflow-y:auto;">${sigRows || '<span style="color:var(--muted);font-size:11.5px;">No cryptographic signatures present yet.</span>'}</div>
      `,
      [
        { label: "Close", onClick: (c) => c() },
        {
          label: "Sign with ECDSA-P256-SHA256 & Save…",
          primary: true,
          onClick: async (close) => {
            const r = await B.api("/pdf/sign-digital", {
              method: "POST",
              json: {
                path: dp,
                signerName: document.getElementById("ds-name").value,
                organization: document.getElementById("ds-org").value,
                email: document.getElementById("ds-email").value,
                reason: document.getElementById("ds-reason").value,
                location: document.getElementById("ds-loc").value,
                visibleSeal: document.getElementById("ds-seal").checked,
                pageNum: tab.currentPage + 1,
              },
            });
            close();
            if (r && r.ok && r.path) {
              await B.openDocumentFromPath(r.path);
              B.showToast("Digitally signed & verified with ECDSA-P256-SHA256!");
            }
          },
        },
      ]
    );
  }

  function openSmartPiiModal(tab) {
    if (!tab) return;
    const unburned = tab.annotations.filter((a) => a.kind === "redact").length;
    B.showModal(
      "Smart PII Pattern Redaction & Exemption Codes",
      `
      ${unburned > 0 ? `<div style="padding:8px;background:rgba(245,158,11,0.15);border-radius:6px;color:var(--warning);font-size:11.5px;">Security Audit: ${unburned} unburned redaction mark(s) detected. Click "Burn-In 220 DPI" after marking to permanently destroy underlying glyphs.</div>` : ""}
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:6px;font-size:12px;">
        <label><input type="checkbox" class="pii-cb" value="email" checked /> Email Addresses</label>
        <label><input type="checkbox" class="pii-cb" value="phone" checked /> Phone Numbers</label>
        <label><input type="checkbox" class="pii-cb" value="ssn" checked /> SSN / National IDs</label>
        <label><input type="checkbox" class="pii-cb" value="card" checked /> Payment Cards (13–16d)</label>
        <label><input type="checkbox" class="pii-cb" value="iban" /> IBAN Bank Numbers</label>
        <label><input type="checkbox" class="pii-cb" value="ipv4" /> IPv4 Addresses</label>
      </div>
      <div class="field-row"><label>Custom Regex / Phrase (optional):</label><input id="pii-custom" placeholder="e.g. ACCT-\\d+ or Confidential Client" /></div>
      <div class="field-row">
        <label>Redaction Exemption Code Overlay:</label>
        <select id="pii-code">
          <option value="[REDACTED]">[REDACTED]</option>
          <option value="FOIA (b)(4)">FOIA (b)(4) Trade Secret</option>
          <option value="FOIA (b)(6)">FOIA (b)(6) Personal Privacy</option>
          <option value="GDPR Art. 17">GDPR Art. 17 Erasure</option>
          <option value="HIPAA PHI">HIPAA Protected PHI</option>
          <option value="PRIVILEGED">ATTORNEY-CLIENT PRIVILEGED</option>
          <option value="">Solid Blackout (No Label)</option>
        </select>
      </div>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Scan & Mark All PII Matches",
          primary: true,
          onClick: (close) => {
            const patterns = {
              email: /[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}/g,
              phone: /(?:\+?\d{1,3}[\s\-.]?)?\(?\d{3}\)?[\s\-.]\d{3}[\s\-.]\d{4}/g,
              ssn: /\b\d{3}-\d{2}-\d{4}\b/g,
              card: /\b(?:\d[ -]*?){13,16}\b/g,
              iban: /\b[A-Z]{2}\d{2}[A-Z0-9]{11,30}\b/g,
              ipv4: /\b(?:\d{1,3}\.){3}\d{1,3}\b/g,
            };
            const activeRxs = [];
            document.querySelectorAll(".pii-cb:checked").forEach((cb) => { if (patterns[cb.value]) activeRxs.push(patterns[cb.value]); });
            const cust = document.getElementById("pii-custom").value.trim();
            if (cust) { try { activeRxs.push(new RegExp(cust, "gi")); } catch (_) {} }
            const code = document.getElementById("pii-code").value;
            tab.exemptionCode = code;

            let marked = 0;
            B.pushUndoSnapshot(tab, "Smart PII Pattern Redaction");
            (tab.textItemsByPage || []).forEach((items, pIdx) => {
              items.forEach((it) => {
                const s = it.str || "";
                for (const rx of activeRxs) {
                  rx.lastIndex = 0;
                  if (rx.test(s)) {
                    tab.annotations.push({
                      id: B.uid(),
                      pageIndex: pIdx,
                      kind: "redact",
                      x: it.nx,
                      y: it.ny,
                      w: Math.max(0.06, it.nw),
                      h: it.nh,
                      color: "#000000",
                      codeText: code,
                    });
                    marked++;
                    break;
                  }
                }
              });
            });
            close();
            B.renderAllOverlays(tab);
            renderInspector();
            B.showToast(`Marked ${marked} PII match(es) across ${tab.pageCount} pages`);
          },
        },
      ]
    );
  }

  async function createCertifiedAuditCopy(tab) {
    const dp = await B.ensureSyncedDiskPath(tab);
    await B.api("/pdf/sign-digital", {
      method: "POST",
      json: {
        path: dp,
        signerName: B.App.persisted.authorName || "Audit Officer",
        organization: "EmDoc Tamper-Evident Audit",
        email: "audit@enterprise.local",
        reason: "Tamper-Evident Certified Copy",
        location: "Local Workstation",
        visibleSeal: true,
        pageNum: 1,
      },
    });
  }

  // =========================================================================
  // 9. Embedded Attachments, 12-Point Preflight & Multi-File Batch Pipelines
  // =========================================================================
  async function openAttachmentsModal() {
    const t = B.activeTab();
    if (!t) return B.showToast("Open a PDF document first");
    const dp = await B.ensureSyncedDiskPath(t);
    const res = await B.api("/pdf/attachments/list", { method: "POST", json: { path: dp, password: t.password || "" } });
    const list = res?.attachments || [];
    const rows = list.map((a) => `
      <div style="display:flex;justify-content:space-between;align-items:center;padding:7px 9px;background:var(--bg);border-radius:6px;font-size:12px;">
        <span>📎 <strong>${B.escapeHtml(a.fileName)}</strong></span>
        <div style="display:flex;gap:6px;">
          <button class="pill-btn" data-ext-att="${B.escapeHtml(a.fileName)}">Extract</button>
          <button class="danger-btn" data-rm-att="${B.escapeHtml(a.fileName)}">✕</button>
        </div>
      </div>
    `).join("");

    B.showModal(
      `Embedded File Attachments & PDF Portfolio (${list.length})`,
      `
      <p style="font-size:12px;color:var(--muted);">Embed Factur-X / ZUGFeRD XML e-invoices, Excel schedules, or reference files inside ISO 32000 <code>/EmbeddedFiles</code>.</p>
      <div style="display:flex;gap:8px;">
        <button class="primary-btn" id="att-add-btn">＋ Attach File(s)…</button>
        <label style="display:flex;align-items:center;gap:6px;font-size:12px;"><input type="checkbox" id="att-portfolio" /> Enable PDF Portfolio View</label>
        ${list.length ? `<button class="pill-btn" id="att-ext-all" style="margin-left:auto;">Extract All</button>` : ""}
      </div>
      <div style="display:flex;flex-direction:column;gap:5px;max-height:210px;overflow-y:auto;">${rows || '<span style="color:var(--muted);">No embedded attachments in this PDF.</span>'}</div>
      `,
      [{ label: "Done", onClick: (c) => c() }]
    );

    document.getElementById("att-add-btn").onclick = async () => {
      const asPort = document.getElementById("att-portfolio").checked;
      const r = await B.api("/pdf/attachments/add", { method: "POST", json: { path: dp, asPortfolio: asPort, password: t.password || "" } });
      if (r && r.ok && r.stagedPath) {
        await reloadTabFromStaged(t, r.stagedPath, "Embedded file attachment(s) into PDF");
        openAttachmentsModal();
      }
    };
    const extAll = document.getElementById("att-ext-all");
    if (extAll) extAll.onclick = async () => { await B.api("/pdf/attachments/extract", { method: "POST", json: { path: dp, password: t.password || "" } }); };
    document.querySelectorAll("[data-ext-att]").forEach((btn) => {
      btn.onclick = () => B.api("/pdf/attachments/extract", { method: "POST", json: { path: dp, fileNames: [btn.dataset.extAtt], password: t.password || "" } });
    });
    document.querySelectorAll("[data-rm-att]").forEach((btn) => {
      btn.onclick = async () => {
        const r = await B.api("/pdf/attachments/remove", { method: "POST", json: { path: dp, fileNames: [btn.dataset.rmAtt], password: t.password || "" } });
        if (r && r.ok && r.stagedPath) {
          await reloadTabFromStaged(t, r.stagedPath, "Removed embedded attachment");
          openAttachmentsModal();
        }
      };
    });
  }

  async function openPreflightModal() {
    const t = B.activeTab();
    if (!t) return B.showToast("Open a PDF first to run Preflight & Accessibility Audit");
    const dp = await B.ensureSyncedDiskPath(t);
    const nonEmpty = (t.pageTexts || []).filter((s) => (s || "").trim().length > 0).length;
    const unburned = t.annotations.filter((a) => a.kind === "redact").length;
    const res = await B.api("/pdf/preflight", {
      method: "POST",
      json: { path: dp, nonEmptyTextPages: nonEmpty, bookmarkCount: t.bookmarks.length, unburnedRedactions: unburned, password: t.password || "" },
    });
    const rep = res?.report;
    if (!rep) return;
    const checksHtml = (rep.checks || []).map((c) => {
      const col = c.status === "PASS" ? "#10b981" : c.status === "WARN" ? "#f59e0b" : "#ef4444";
      return `<div style="padding:8px 10px;background:var(--bg);border-radius:6px;border-left:3px solid ${col};font-size:11.5px;">
        <strong>[${c.status}] ${B.escapeHtml(c.category)} — ${B.escapeHtml(c.title)}</strong>
        <div style="color:var(--muted);margin-top:2px;">${B.escapeHtml(c.detail)}</div>
      </div>`;
    }).join("");

    B.showModal(
      `PDF/UA Accessibility, Standards Preflight & XRef Audit (${B.formatBytes(rep.fileSizeBytes)})`,
      `
      <div style="display:flex;gap:10px;font-weight:700;font-size:12px;">
        <span style="color:#10b981;">✓ ${rep.passCount} Passed</span>
        <span style="color:#f59e0b;">⚠ ${rep.warnCount} Warnings</span>
        <span style="color:#ef4444;">✕ ${rep.failCount} Critical</span>
      </div>
      <div style="display:flex;flex-direction:column;gap:6px;max-height:260px;overflow-y:auto;">${checksHtml}</div>
      `,
      [
        { label: "Close", onClick: (c) => c() },
        {
          label: "Auto-Fix Metadata & Repair XRef Table",
          primary: true,
          onClick: async (close) => {
            const r = await B.api("/pdf/repair", { method: "POST", json: { path: dp, title: t.title } });
            close();
            if (r && r.ok && r.stagedPath) await reloadTabFromStaged(t, r.stagedPath, "Rebuilt clean XRef table & PDF/UA compliance properties");
          },
        },
      ]
    );
  }

  function openBatchPipelineModal() {
    B.showModal(
      "Enterprise Multi-File Batch Pipeline Processor",
      `
      <p style="font-size:12px;color:var(--muted);">Select a repeatable document governance workflow and execute across multiple PDF files with SHA-256 verification.</p>
      <div class="field-row">
        <label>Pipeline Workflow:</label>
        <select id="bp-preset">
          <option value="distribution">Prepare for External Distribution (Sanitize + Watermark + Optimize)</option>
          <option value="bates">Legal Discovery Production (Sequential Multi-File Bates Numbering)</option>
          <option value="encrypt">Confidential Finance Pack (Batch FIPS AES-256 Encryption)</option>
          <option value="compress">Archive Storage Optimization (Batch Stream Compression)</option>
        </select>
      </div>
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;">
        <div class="field-row"><label>Watermark / Bates Prefix:</label><input id="bp-param" value="CONFIDENTIAL" /></div>
        <div class="field-row"><label>Batch AES-256 Password (if Encrypt):</label><input type="password" id="bp-pw" placeholder="Enterprise2026!" /></div>
      </div>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Select PDFs & Execute Pipeline…",
          primary: true,
          onClick: async (close) => {
            const preset = document.getElementById("bp-preset").value;
            const param = document.getElementById("bp-param").value;
            const pw = document.getElementById("bp-pw").value;
            const r = await B.api("/pdf/batch-pipeline", {
              method: "POST",
              json: { files: [], preset, watermarkText: param, batesPrefix: param || "PROD-", password: pw },
            });
            close();
            if (r && r.ok && r.results) {
              const okCount = r.results.filter((x) => x.status === "SUCCESS").length;
              B.showToast(`Batch Pipeline processed ${okCount}/${r.results.length} PDFs → ${r.outDir}`);
            }
          },
        },
      ]
    );
  }

  function openPaperTemplateModal() {
    B.showModal(
      "Create New PDF Document or Engineering Template",
      `
      <div class="field-row">
        <label>Page Template:</label>
        <select id="tpl-style">
          <option value="blank">Clean Blank Sheet</option>
          <option value="ruled">Ruled Legal / Executive Meeting Pad</option>
          <option value="grid">5mm Engineering &amp; Architecture Graph Grid</option>
          <option value="dot">5mm Precision Dot Grid</option>
        </select>
      </div>
      <div class="field-row">
        <label>Paper Size:</label>
        <select id="tpl-size">
          <option value="612x792">US Letter (8.5 × 11 in)</option>
          <option value="595x842">ISO A4 (210 × 297 mm)</option>
          <option value="612x1008">US Legal (8.5 × 14 in)</option>
          <option value="842x1191">ISO A3 Blueprint</option>
        </select>
      </div>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Create Document",
          primary: true,
          onClick: async (close) => {
            const style = document.getElementById("tpl-style").value;
            const [w, h] = document.getElementById("tpl-size").value.split("x").map(Number);
            const doc = await PDFLib.PDFDocument.create();
            const p = doc.addPage([w, h]);
            const gridCol = PDFLib.rgb(0.82, 0.87, 0.95);
            if (style === "ruled") {
              for (let y = 48; y < h - 48; y += 22) p.drawLine({ start: { x: 42, y }, end: { x: w - 42, y }, thickness: 0.6, color: gridCol });
              p.drawLine({ start: { x: 76, y: 36 }, end: { x: 76, y: h - 36 }, thickness: 0.9, color: PDFLib.rgb(0.94, 0.65, 0.65) });
            } else if (style === "grid") {
              for (let x = 28; x < w - 20; x += 18) p.drawLine({ start: { x, y: 28 }, end: { x, y: h - 28 }, thickness: 0.45, color: gridCol });
              for (let y = 28; y < h - 20; y += 18) p.drawLine({ start: { x: 28, y }, end: { x: w - 28, y }, thickness: 0.45, color: gridCol });
            } else if (style === "dot") {
              for (let x = 36; x < w - 28; x += 18) {
                for (let y = 36; y < h - 28; y += 18) p.drawCircle({ x, y, size: 0.8, color: PDFLib.rgb(0.65, 0.72, 0.82) });
              }
            }
            const bytes = await doc.save();
            close();
            await B.loadTabFromBytes("", `Untitled_${style}.pdf`, bytes, 0);
          },
        },
      ]
    );
  }

  // =========================================================================
  // 10. Precision Viewing: 3x Loupe, Two-Up, Grid, Auto-Scroll & Find/Replace
  // =========================================================================
  function updateLoupeMagnifier(ev, srcCanvas) {
    const lens = document.getElementById("loupe-lens");
    if (!lens || !srcCanvas) return;
    lens.classList.remove("hidden");
    lens.style.left = (ev.clientX + 18) + "px";
    lens.style.top = (ev.clientY - 105) + "px";
    const r = srcCanvas.getBoundingClientRect();
    const sx = ((ev.clientX - r.left) / r.width) * srcCanvas.width;
    const sy = ((ev.clientY - r.top) / r.height) * srcCanvas.height;
    const lctx = lens.getContext("2d");
    lctx.fillStyle = "#fff";
    lctx.fillRect(0, 0, 210, 210);
    lctx.drawImage(srcCanvas, sx - 35, sy - 35, 70, 70, 0, 0, 210, 210);
  }

  function openExecutiveSummaryModal() {
    const t = B.activeTab();
    if (!t) return;
    const full = (t.pageTexts || []).join("\n\n");
    const words = full.trim() ? full.trim().split(/\s+/).length : 0;
    const chars = full.length;
    const estTokens = Math.round(words * 1.33);
    const sentences = full.split(/[.!?]+\s+/).map((s) => s.trim()).filter((s) => s.length > 35 && s.length < 220).slice(0, 5);
    const bullets = sentences.map((s) => `<li>${B.escapeHtml(s)}.</li>`).join("");

    B.showModal(
      "Document Analytics, Word/Token Count & On-Device Summary",
      `
      <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:8px;text-align:center;">
        <div style="padding:10px;background:var(--bg);border-radius:7px;"><strong>${t.pageCount}</strong><div style="font-size:10.5px;color:var(--muted);">Pages</div></div>
        <div style="padding:10px;background:var(--bg);border-radius:7px;"><strong>${words.toLocaleString()}</strong><div style="font-size:10.5px;color:var(--muted);">Words</div></div>
        <div style="padding:10px;background:var(--bg);border-radius:7px;"><strong>${estTokens.toLocaleString()}</strong><div style="font-size:10.5px;color:var(--muted);">LLM Tokens</div></div>
        <div style="padding:10px;background:var(--bg);border-radius:7px;"><strong>~${Math.max(1, Math.ceil(words / 200))}m</strong><div style="font-size:10.5px;color:var(--muted);">Read Time</div></div>
      </div>
      <div style="font-size:11.5px;color:var(--muted);">Characters: ${chars.toLocaleString()} • Bookmarks: ${t.bookmarks.length} • Active Markups: ${t.annotations.length}</div>
      <strong style="font-size:12px;">Key Extracted Highlights (100% Local Heuristic):</strong>
      <ul style="padding-left:18px;font-size:11.5px;line-height:1.55;color:var(--muted);">${bullets || "<li>Run Offline Neural OCR if this is a scanned image document.</li>"}</ul>
      `,
      [{ label: "Done", primary: true, onClick: (c) => c() }]
    );
  }

  // =========================================================================
  // 10b. Chrome & Edge Extension, PDF/A-2b, Poster Tile Split, Dual Compare, Sanitizer & XFDF
  // =========================================================================
  function openBrowserExtensionModal() {
    const extDir = B.App.winStatus?.browserExtensionDir || "%LOCALAPPDATA%\\Programs\\EmDoc\\browser-extension";
    B.showModal(
      "Google Chrome & Microsoft Edge PDF Extension (Manifest V3)",
      `
      <p style="font-size:12px;color:var(--muted);">EmDoc bundles a 100% offline Manifest V3 companion extension for <strong>Google Chrome</strong> and <strong>Microsoft Edge</strong> on Windows 10 &amp; 11.</p>
      <div style="padding:10px 12px;background:var(--bg);border-radius:8px;font-size:11.5px;line-height:1.65;">
        <strong>Quick 30-Second Installation:</strong><br />
        1. Click <strong>Open Extension Folder</strong> below.<br />
        2. In Chrome or Edge, open <code>chrome://extensions</code> or <code>edge://extensions</code> and enable <strong>Developer mode</strong>.<br />
        3. Click <strong>Load unpacked</strong> and select the opened <code>browser-extension</code> folder.<br />
        4. <em>(Optional Native Messaging)</em> Paste the Extension ID below to bind direct stdio Native Messaging:
      </div>
      <div class="field-row">
        <label>Installed Extension Path:</label>
        <input value="${B.escapeHtml(extDir)}" readonly />
      </div>
      <div style="display:flex;gap:6px;">
        <input id="ext-id-bind" placeholder="Optional Extension ID (32-char) for Native Messaging…" style="flex:1;background:var(--bg);border:1px solid var(--border);border-radius:6px;padding:6px 10px;" />
        <button class="pill-btn" id="btn-bind-host" type="button">Bind Native Host</button>
      </div>
      `,
      [
        {
          label: "Copy chrome://extensions",
          onClick: () => {
            navigator.clipboard?.writeText("chrome://extensions");
            B.showToast("Copied chrome://extensions to clipboard");
          },
        },
        {
          label: "Open Extension Folder",
          primary: true,
          onClick: async () => {
            await B.api("/win/open-extension-folder", { method: "POST" });
            B.showToast("Opened browser-extension folder in Windows Explorer");
          },
        },
        { label: "Done", onClick: (c) => c() },
      ]
    );
    const bindBtn = document.getElementById("btn-bind-host");
    if (bindBtn) {
      bindBtn.onclick = async () => {
        const id = document.getElementById("ext-id-bind").value.trim();
        const r = await B.api("/win/register-browser-host", { method: "POST", json: { extensionId: id } });
        if (r && r.ok) {
          if (r.status) B.App.winStatus = r.status;
          B.showToast("Registered Chrome & Edge Native Messaging Host ✓");
        }
      };
    }
  }

  async function createPdfFromTextOrHtml(title, bodyText) {
    const doc = await PDFLib.PDFDocument.create();
    const font = await doc.embedFont(PDFLib.StandardFonts.Helvetica);
    const bold = await doc.embedFont(PDFLib.StandardFonts.HelveticaBold);
    const cleanLines = [];
    const paras = (bodyText || "").replace(/\r\n/g, "\n").split("\n");
    for (const para of paras) {
      const words = para.split(/\s+/);
      let cur = "";
      for (const w of words) {
        if ((cur + " " + w).length > 86) {
          cleanLines.push(cur.trim());
          cur = w;
        } else {
          cur += (cur ? " " : "") + w;
        }
      }
      cleanLines.push(cur.trim());
    }

    let page = doc.addPage([612, 792]);
    let y = 740;
    await B.drawUnicodeSafePdfText(doc, page, (title || "Web Capture").slice(0, 68), {
      x: 50, y, size: 16, font: bold, color: PDFLib.rgb(0.08, 0.16, 0.36), hexColor: "#14295c", bold: true,
    });
    y -= 26;

    for (const ln of cleanLines) {
      if (y < 52) {
        page = doc.addPage([612, 792]);
        y = 744;
      }
      if (ln) {
        await B.drawUnicodeSafePdfText(doc, page, ln, {
          x: 50, y, size: 10.5, font, color: PDFLib.rgb(0.1, 0.12, 0.16), hexColor: "#191e29",
        });
      }
      y -= 15;
    }
    const bytes = await doc.save();
    const safeName = (title || "Captured_Page").replace(/[^A-Za-z0-9_\- ]+/g, "").trim().slice(0, 40) || "Captured_Page";
    await B.loadTabFromBytes("", safeName + ".pdf", bytes, 0);
  }

  async function handleBrowserCompanionLink(u) {
    const cmd = u.searchParams.get("cmd") || "open_url";
    const url = u.searchParams.get("url") || "";
    const title = u.searchParams.get("title") || "Browser Document";
    const text = u.searchParams.get("text") || "";

    if (cmd === "webpage_to_pdf" || cmd === "text_to_pdf") {
      await createPdfFromTextOrHtml(title, text || `Captured from ${url}`);
      return;
    }
    if (url.toLowerCase().startsWith("file:///")) {
      const localPath = decodeURIComponent(url.replace(/^file:\/\/\/?/i, "")).replace(/\//g, "\\");
      await B.openDocumentFromPath(localPath);
    }
    const t = B.activeTab();
    if (!t) return;
    if (cmd === "ocr_url") openOfflineOcrModal();
    else if (cmd === "sign_url") openDigitalSignatureModal(t);
    else if (cmd === "redact_url") openSmartPiiModal(t);
  }

  async function exportPdfAFlow() {
    const t = B.activeTab();
    if (!t) return B.showToast("Open a PDF first to export ISO PDF/A-2b");
    const dp = await B.ensureSyncedDiskPath(t);
    const r = await B.api("/pdf/pdfa-export", {
      method: "POST",
      json: { path: dp, title: t.title, author: B.App.persisted.authorName || "Enterprise Archive" },
    });
    if (r && r.ok) B.showToast("Saved ISO 19005 PDF/A-2b Archive → " + r.path);
  }

  function openPosterTileModal() {
    const t = B.activeTab();
    if (!t) return B.showToast("Open a PDF blueprint or poster first");
    B.showModal(
      "Poster & Large-Format Blueprint Tile Split",
      `
      <p style="font-size:12px;color:var(--muted);">Split oversized pages or CAD blueprints across tiled standard sheets with 18pt assembly overlap and corner cut marks.</p>
      <div class="field-row">
        <label>Tile Grid Per Page:</label>
        <select id="tile-grid">
          <option value="2">2 × 2 Grid (4 Tiled Sheets / Page)</option>
          <option value="3">3 × 3 Grid (9 Tiled Sheets / Page)</option>
        </select>
      </div>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Tile Pages",
          primary: true,
          onClick: async (close) => {
            const n = parseInt(document.getElementById("tile-grid").value || "2", 10);
            close();
            await B.mutatePdfStructure(t, async (doc) => {
              const out = await PDFLib.PDFDocument.create();
              const overlap = 18;
              for (let pIdx = 0; pIdx < doc.getPageCount(); pIdx++) {
                const srcPage = doc.getPage(pIdx);
                const { width, height } = srcPage.getSize();
                const cellW = width / n;
                const cellH = height / n;
                for (let row = n - 1; row >= 0; row--) {
                  for (let col = 0; col < n; col++) {
                    const [copied] = await out.copyPages(doc, [pIdx]);
                    const cx = Math.max(0, col * cellW - overlap / 2);
                    const cy = Math.max(0, row * cellH - overlap / 2);
                    const cw = Math.min(width - cx, cellW + overlap);
                    const ch = Math.min(height - cy, cellH + overlap);
                    copied.setCropBox(cx, cy, cw, ch);
                    // Corner cut mark
                    copied.drawRectangle({ x: cx + 4, y: cy + 4, width: cw - 8, height: ch - 8, borderColor: PDFLib.rgb(0.65, 0.65, 0.7), borderWidth: 0.4, opacity: 0.6 });
                    out.addPage(copied);
                  }
                }
              }
              return await out.save();
            }, `Tiled pages into ${n}×${n} poster sheets with cut marks`);
          },
        },
      ]
    );
  }

  async function openDualCompareModal() {
    const t = B.activeTab();
    if (!t) return B.showToast("Open the base PDF first");
    const picked = await B.api("/dialog/open", { method: "POST", json: { title: "Select Second PDF to Compare Against " + t.title, multiSelect: false } });
    if (!picked.paths || !picked.paths.length) return;
    const resp = await fetch(`/api/file/bytes?path=${encodeURIComponent(picked.paths[0])}&token=${B.TOKEN}`);
    const bytesB = new Uint8Array(await resp.arrayBuffer());
    const docB = await B.openPdfJsDoc(bytesB, "");

    const renderPreview = async (doc, idx) => {
      const c = document.createElement("canvas");
      c.width = 270; c.height = 350;
      const ctx = c.getContext("2d");
      ctx.fillStyle = "#fff"; ctx.fillRect(0, 0, c.width, c.height);
      if (idx <= doc.numPages) {
        const p = await doc.getPage(idx);
        const vp = p.getViewport({ scale: 270 / p.getViewport({ scale: 1 }).width });
        c.height = Math.round(vp.height);
        await p.render({ canvasContext: ctx, viewport: vp }).promise;
      }
      return c;
    };

    const pNum = t.currentPage + 1;
    const cA = await renderPreview(t.pdfJsDoc, pNum);
    const cB = await renderPreview(docB, pNum);
    const diffC = document.createElement("canvas");
    diffC.width = cA.width; diffC.height = Math.min(cA.height, cB.height);
    const dCtx = diffC.getContext("2d");
    const dA = cA.getContext("2d").getImageData(0, 0, diffC.width, diffC.height).data;
    const dB = cB.getContext("2d").getImageData(0, 0, diffC.width, diffC.height).data;
    const out = dCtx.createImageData(diffC.width, diffC.height);
    let diffPx = 0;
    for (let k = 0; k < out.data.length; k += 4) {
      const delta = Math.abs(dA[k] - dB[k]) + Math.abs(dA[k + 1] - dB[k + 1]) + Math.abs(dA[k + 2] - dB[k + 2]);
      if (delta > 38) {
        diffPx++;
        out.data[k] = 235; out.data[k + 1] = 28; out.data[k + 2] = 96; out.data[k + 3] = 255;
      } else {
        const g = Math.min(255, Math.round((dB[k] + 510) / 3));
        out.data[k] = out.data[k + 1] = out.data[k + 2] = g; out.data[k + 3] = 255;
      }
    }
    dCtx.putImageData(out, 0, 0);
    const pct = ((diffPx / (diffC.width * diffC.height)) * 100).toFixed(2);

    // Semantic Line-by-Line Clause Diff on Active Page
    let textB = "";
    if (pNum <= docB.numPages) {
      const pb = await docB.getPage(pNum);
      const tc = await pb.getTextContent();
      textB = tc.items.map((i) => i.str).join(" ");
    }
    const setA = new Set((t.pageTexts[t.currentPage] || "").split(/[.!?\n]+/).map((s) => s.trim()).filter((s) => s.length > 4));
    const setB = new Set(textB.split(/[.!?\n]+/).map((s) => s.trim()).filter((s) => s.length > 4));
    const removed = [...setA].filter((x) => !setB.has(x)).slice(0, 8);
    const added = [...setB].filter((x) => !setA.has(x)).slice(0, 8);

    const diffLinesHtml = [
      ...removed.map((r) => `<div style="color:#f87171;">− ${B.escapeHtml(r)}</div>`),
      ...added.map((a) => `<div style="color:#34d399;">+ ${B.escapeHtml(a)}</div>`),
    ].join("") || '<div style="color:var(--muted);">No semantic text differences detected on this page.</div>';

    B.showModal(
      `Visual Pixel-Diff & Semantic Clause Compare — Page ${pNum} (${pct}% changed)`,
      `
      <div style="display:grid;grid-template-columns:1fr 1fr 1fr;gap:8px;text-align:center;font-size:11px;">
        <div><strong>Base (${t.pageCount}p)</strong><img src="${cA.toDataURL()}" style="max-width:100%;border-radius:5px;margin-top:4px;" /></div>
        <div><strong>Compared (${docB.numPages}p)</strong><img src="${cB.toDataURL()}" style="max-width:100%;border-radius:5px;margin-top:4px;" /></div>
        <div><strong style="color:#ec4899;">Pixel Diff</strong><img src="${diffC.toDataURL()}" style="max-width:100%;border-radius:5px;margin-top:4px;" /></div>
      </div>
      <strong style="font-size:11.5px;">Clause / Sentence Text Diff:</strong>
      <div style="padding:8px;background:var(--bg);border-radius:6px;font-size:11px;max-height:110px;overflow-y:auto;font-family:Consolas,monospace;">${diffLinesHtml}</div>
      `,
      [{ label: "Close", primary: true, onClick: (c) => c() }]
    );
  }

  function openGranularSanitizerModal() {
    const t = B.activeTab();
    if (!t) return B.showToast("Open a PDF first");
    B.showModal(
      "Granular Document Sanitizer & Hidden-Data Scrubber",
      `
      <p style="font-size:12px;color:var(--muted);">Choose exact hidden layers and metadata categories to scrub before external legal or regulatory sharing:</p>
      <label><input type="checkbox" id="san-meta" checked /> Strip Document Info Metadata (Title, Author, Subject, Keywords, Creator)</label>
      <label><input type="checkbox" id="san-ann" checked /> Strip Unflattened Comments, Notes &amp; Review Markups</label>
      <label><input type="checkbox" id="san-bm" /> Strip Bookmarks &amp; Navigation Outlines</label>
      <label><input type="checkbox" id="san-form" /> Flatten Interactive AcroForm Widgets</label>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Scrub Selected Categories",
          primary: true,
          onClick: async (close) => {
            const doMeta = document.getElementById("san-meta").checked;
            const doAnn = document.getElementById("san-ann").checked;
            const doBm = document.getElementById("san-bm").checked;
            const doForm = document.getElementById("san-form").checked;
            close();
            await B.mutatePdfStructure(t, async (doc) => {
              if (doMeta) {
                doc.setTitle(""); doc.setAuthor(""); doc.setSubject(""); doc.setKeywords([]); doc.setCreator("EmDoc Sanitizer"); doc.setProducer("");
              }
              if (doForm) {
                try { doc.getForm().flatten(); } catch (_) {}
              }
              if (doAnn) t.annotations = [];
              if (doBm) t.bookmarks = [];
            }, "Scrubbed selected hidden metadata & interactive layers");
          },
        },
      ]
    );
  }

  async function exportXfdfFlow() {
    const t = B.activeTab();
    if (!t) return B.showToast("Open a PDF first");
    const itemsXml = t.annotations.filter((a) => a.kind !== "ocr_text").map((a) => {
      return `    <text page="${a.pageIndex}" rect="${((a.x || 0) * 612).toFixed(1)},${((1 - (a.y || 0)) * 792).toFixed(1)},${(((a.x || 0) + (a.w || 0.2)) * 612).toFixed(1)},${((1 - (a.y || 0) - (a.h || 0.04)) * 792).toFixed(1)}" title="${B.escapeHtml(a.author || "Reviewer")}" subject="${B.escapeHtml(a.kind)}"><contents>${B.escapeHtml(a.text || a.codeText || "")}</contents></text>`;
    }).join("\n");
    const xfdf = `<?xml version="1.0" encoding="UTF-8"?>\n<xfdf xmlns="http://ns.adobe.com/xfdf/" xml:space="preserve">\n  <f href="${B.escapeHtml(t.title)}"/>\n  <annots>\n${itemsXml}\n  </annots>\n</xfdf>`;
    await B.api("/export/write-text", {
      method: "POST",
      json: { defaultName: t.title.replace(/\.pdf$/i, "") + ".xfdf", ext: "xfdf", filterLabel: "ISO 19444 XFDF Annotations (*.xfdf)", content: xfdf },
    });
    B.showToast("Exported ISO 19444 .xfdf annotations file");
  }

  async function importDroppedAnnotationFile(tab, file) {
    const raw = await file.text();
    B.pushUndoSnapshot(tab, "Import Annotation File");
    if (file.name.toLowerCase().endsWith(".json")) {
      const parsed = JSON.parse(raw);
      if (Array.isArray(parsed.annotations)) tab.annotations.push(...parsed.annotations);
      if (Array.isArray(parsed.bookmarks)) tab.bookmarks.push(...parsed.bookmarks);
    } else {
      const parser = new DOMParser();
      const xml = parser.parseFromString(raw, "application/xml");
      xml.querySelectorAll("annots > *").forEach((node) => {
        const page = parseInt(node.getAttribute("page") || "0", 10);
        const contents = node.querySelector("contents")?.textContent || node.textContent || "Imported XFDF Note";
        tab.annotations.push({ id: B.uid(), pageIndex: page, kind: "note", x: 0.15, y: 0.15, w: 0.28, h: 0.045, text: contents.trim(), author: node.getAttribute("title") || "XFDF", status: "open" });
      });
    }
    B.renderAllOverlays(tab);
    renderInspector();
    B.showToast("Imported " + file.name);
  }

  // =========================================================================
  // 11. Register Enterprise Tools & Bind All Toolbar Events
  // =========================================================================
  function registerEnterpriseSuite(bridge) {
    B = bridge;
    const extraTools = [
      { title: "Edit Existing PDF Text", desc: "Click any PDF text block to edit in-place.", act: async () => { await B.openPdfIntoMode("edit"); const t = B.activeTab(); if (t) { t.tool = "edit_existing"; B.renderShell(); } } },
      { title: "Offline Neural OCR", desc: "4-language WASM LSTM searchable OCR.", act: () => openOfflineOcrModal() },
      { title: "Export Word / Excel / PPTX", desc: "Offline .docx, .xlsx, .pptx, .html & .rtf.", act: () => openExportStudioModal() },
      { title: "Save ISO PDF/A-2b Archive", desc: "ISO 19005 archival compliance tagging.", act: () => exportPdfAFlow() },
      { title: "Chrome & Edge Extension", desc: "Manifest V3 PDF companion & Native Host.", act: () => openBrowserExtensionModal() },
      { title: "X.509 Digital Signatures", desc: "ECDSA-P256-SHA256 & PKCS#7 sign/verify.", act: async () => { await B.openPdfIntoMode("redact"); openDigitalSignatureModal(B.activeTab()); } },
      { title: "Smart PII Pattern Redact", desc: "Auto-redact SSN, cards, emails + FOIA codes.", act: async () => { await B.openPdfIntoMode("redact"); openSmartPiiModal(B.activeTab()); } },
      { title: "Passwords & Permissions", desc: "AES-256 encrypt, change, or unlock PDFs.", act: async () => { await B.openPdfIntoMode("redact"); openPasswordStudioModal(B.activeTab()); } },
      { title: "Granular Data Sanitizer", desc: "Scrub metadata, notes, forms & outlines.", act: async () => { await B.openPdfIntoMode("redact"); openGranularSanitizerModal(); } },
      { title: "Comments & XFDF Interop", desc: "Threaded replies, status & ISO .xfdf IO.", act: () => B.openPdfIntoMode("comments") },
      { title: "Export ISO .xfdf Markup", desc: "Standard SharePoint / DMS annotation XML.", act: () => exportXfdfFlow() },
      { title: "Vector Draw, Shapes & Eraser", desc: "Pen, arrows, ovals, cloud polygons & eraser.", act: () => B.openPdfIntoMode("annotate") },
      { title: "Prepare & Fill AcroForms", desc: "Text, check, radio, dropdown & CSV export.", act: () => B.openPdfIntoMode("forms") },
      { title: "Attachments & Portfolio", desc: "Embed/extract Factur-X XML & files.", act: () => openAttachmentsModal() },
      { title: "PDF/UA Preflight & Repair", desc: "Accessibility check, space audit & XRef fix.", act: () => openPreflightModal() },
      { title: "Batch Action Pipelines", desc: "Multi-file Bates, Watermark, Encrypt & Compress.", act: () => openBatchPipelineModal() },
      { title: "Dual Visual & Text Compare", desc: "Magenta pixel-diff + clause text diff.", act: async () => { await B.openPdfIntoMode("view"); openDualCompareModal(); } },
      { title: "Poster / Blueprint Tile Split", desc: "Tile large CAD pages across 2×2 or 3×3 sheets.", act: async () => { await B.openPdfIntoMode("organize"); openPosterTileModal(); } },
      { title: "Header, Footer & Bates #", desc: "Running page numbers, dates & legal indexing.", act: async () => { await B.openPdfIntoMode("edit"); openHeaderFooterModal(B.activeTab()); } },
      { title: "Dynamic & Legal Stamps", desc: "Approved, Confidential, Void & timestamp seals.", act: async () => { await B.openPdfIntoMode("edit"); openStampPickerModal(B.activeTab()); } },
      { title: "Paper & Grid Templates", desc: "Create Blank, Legal Ruled, Graph or Dot PDFs.", act: () => openPaperTemplateModal() },
      { title: "Overlay Letterhead PDF", desc: "Stamp company stationery across all pages.", act: async () => { await B.openPdfIntoMode("edit"); runOverlayPdfFlow(B.activeTab()); } },
      { title: "Executive Summary & Stats", desc: "Word count, LLM tokens & key takeaways.", act: async () => { await B.openPdfIntoMode("view"); openExecutiveSummaryModal(); } },
      { title: "Certified SHA-256 Copy", desc: "Tamper-evident cryptographic audit copy.", act: async () => { await B.openPdfIntoMode("redact"); createCertifiedAuditCopy(B.activeTab()); } },
    ];
    B.HOME_TOOLS.unshift(...extraTools);
  }

  function bindEnterpriseEvents(bridge) {
    B = bridge;
    const byId = (id) => document.getElementById(id);

    if (byId("home-tool-filter")) byId("home-tool-filter").oninput = () => B.renderHomeTools();
    if (byId("btn-chrome-ext-setup")) byId("btn-chrome-ext-setup").onclick = openBrowserExtensionModal;
    if (byId("hero-new-blank")) byId("hero-new-blank").onclick = openPaperTemplateModal;
    if (byId("btn-batch-pipeline")) byId("btn-batch-pipeline").onclick = openBatchPipelineModal;
    if (byId("nav-batch-home")) byId("nav-batch-home").onclick = openBatchPipelineModal;
    if (byId("ws-ocr-btn")) byId("ws-ocr-btn").onclick = openOfflineOcrModal;
    if (byId("ws-export-btn")) byId("ws-export-btn").onclick = openExportStudioModal;
    if (byId("ws-preflight-btn")) byId("ws-preflight-btn").onclick = openPreflightModal;
    if (byId("ws-attach-btn")) byId("ws-attach-btn").onclick = openAttachmentsModal;
    if (byId("status-stats")) byId("status-stats").onclick = openExecutiveSummaryModal;

    if (byId("btn-two-up")) {
      byId("btn-two-up").onclick = (e) => {
        B.App.isTwoUpView = !B.App.isTwoUpView;
        e.currentTarget.classList.toggle("active", B.App.isTwoUpView);
        B.renderShell();
      };
    }
    if (byId("btn-grid-overlay")) {
      byId("btn-grid-overlay").onclick = (e) => {
        B.App.isGridRulersOn = !B.App.isGridRulersOn;
        e.currentTarget.classList.toggle("active", B.App.isGridRulersOn);
        document.querySelectorAll("#primary-viewport .page-wrapper").forEach((w) => w.classList.toggle("grid-rulers-on", B.App.isGridRulersOn));
      };
    }
    if (byId("btn-loupe-tool")) {
      byId("btn-loupe-tool").onclick = (e) => {
        B.App.isLoupeOn = !B.App.isLoupeOn;
        e.currentTarget.classList.toggle("active", B.App.isLoupeOn);
        if (!B.App.isLoupeOn) byId("loupe-lens")?.classList.add("hidden");
      };
    }
    if (byId("btn-autoscroll")) {
      byId("btn-autoscroll").onclick = (e) => {
        if (B.App.autoScrollTimer) {
          clearInterval(B.App.autoScrollTimer);
          B.App.autoScrollTimer = null;
          e.currentTarget.classList.remove("active");
        } else {
          B.App.autoScrollTimer = setInterval(() => {
            const vp = byId("primary-viewport");
            if (vp) vp.scrollTop += 2;
          }, 30);
          e.currentTarget.classList.add("active");
        }
      };
    }

    // Find & Redact + Find & Replace in Search Banner
    if (byId("find-redact-all")) {
      byId("find-redact-all").onclick = () => {
        const t = B.activeTab();
        if (!t || !B.App.searchState.matches.length) return;
        B.pushUndoSnapshot(t, "Redact Search Matches");
        B.App.searchState.matches.forEach((m) => {
          t.annotations.push({ id: B.uid(), pageIndex: m.pageIndex, kind: "redact", x: m.nx, y: m.ny, w: m.nw, h: m.nh, color: "#000000", codeText: t.exemptionCode || "[REDACTED]" });
        });
        B.renderAllOverlays(t);
        renderInspector();
        B.showToast(`Marked ${B.App.searchState.matches.length} match(es) for redaction`);
      };
    }
    const replaceMatches = (all) => {
      const t = B.activeTab();
      const repTxt = byId("replace-input")?.value ?? "";
      const matches = B.App.searchState.matches || [];
      if (!t || !matches.length) return;
      B.pushUndoSnapshot(t, all ? "Replace All Matches" : "Replace Match");
      const targets = all ? matches : [matches[B.App.searchState.currentIdx] || matches[0]];
      targets.forEach((m) => {
        t.annotations.push({
          id: B.uid(),
          pageIndex: m.pageIndex,
          kind: "text_replace",
          x: m.nx,
          y: m.ny,
          w: Math.max(m.nw, repTxt.length * 0.011),
          h: m.nh,
          text: repTxt,
          fontFamily: "Helvetica",
          fontSize: Math.max(9, Math.round(m.nh * 792 * 0.72)),
          color: "#0f172a",
          bgMask: "#ffffff",
        });
      });
      B.renderAllOverlays(t);
      renderInspector();
      B.showToast(`Replaced ${targets.length} occurrence(s)`);
    };
    if (byId("btn-replace-one")) byId("btn-replace-one").onclick = () => replaceMatches(false);
    if (byId("btn-replace-all")) byId("btn-replace-all").onclick = () => replaceMatches(true);

    // Unsaved-changes guard when closing desktop window
    window.addEventListener("beforeunload", (ev) => {
      if (App.tabs.some((t) => t.isModified)) {
        ev.preventDefault();
        ev.returnValue = "";
      }
    });

    // Delete & Arrow-Key Nudge + Spacebar Pan + Global Enterprise Shortcuts (Ctrl+D Properties, Ctrl+/ Shortcuts)
    let panOrigin = null;
    window.addEventListener("keydown", (e) => {
      const inInput = ["INPUT", "TEXTAREA", "SELECT"].includes(document.activeElement?.tagName);
      const ctrl = e.ctrlKey || e.metaKey;
      if (ctrl && e.key.toLowerCase() === "d" && !e.altKey) {
        e.preventDefault();
        openDocumentPropertiesModal();
        return;
      }
      if ((ctrl && e.key === "/") || (e.key === "?" && !inInput)) {
        e.preventDefault();
        openShortcutsHelpModal();
        return;
      }
      if (e.code === "Space" && !inInput && !B.App.isHomeActive) {
        B.App.isSpacePanning = true;
        byId("primary-viewport")?.classList.add("panning");
      }
      if (inInput) return;
      const t = B.activeTab();
      if (!t || !t.selectedAnnId) return;
      const sel = t.annotations.find((a) => a.id === t.selectedAnnId);
      if (!sel) return;
      if (e.key === "Delete" || e.key === "Backspace") {
        e.preventDefault();
        B.pushUndoSnapshot(t, "Delete Selected Element");
        t.annotations = t.annotations.filter((a) => a.id !== t.selectedAnnId);
        t.selectedAnnId = null;
        B.renderAllOverlays(t);
        renderInspector();
      } else if (["ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight"].includes(e.key)) {
        e.preventDefault();
        const step = e.shiftKey ? 0.015 : 0.003;
        if (e.key === "ArrowLeft") sel.x = Math.max(0, (sel.x || 0) - step);
        if (e.key === "ArrowRight") sel.x = Math.min(0.95, (sel.x || 0) + step);
        if (e.key === "ArrowUp") sel.y = Math.max(0, (sel.y || 0) - step);
        if (e.key === "ArrowDown") sel.y = Math.min(0.95, (sel.y || 0) + step);
        B.renderAllOverlays(t);
      }
    });
    window.addEventListener("keyup", (e) => {
      if (e.code === "Space") {
        B.App.isSpacePanning = false;
        panOrigin = null;
        byId("primary-viewport")?.classList.remove("panning");
      }
    });
    const pvp = byId("primary-viewport");
    if (pvp) {
      pvp.addEventListener("mousedown", (e) => {
        if (B.App.isSpacePanning) {
          e.stopPropagation();
          panOrigin = { x: e.clientX, y: e.clientY, sl: pvp.scrollLeft, st: pvp.scrollTop };
        }
      }, true);
      window.addEventListener("mousemove", (e) => {
        if (panOrigin && B.App.isSpacePanning) {
          pvp.scrollLeft = panOrigin.sl - (e.clientX - panOrigin.x);
          pvp.scrollTop = panOrigin.st - (e.clientY - panOrigin.y);
        }
      });
      window.addEventListener("mouseup", () => { panOrigin = null; });
    }

    if (byId("hero-sample-guide")) byId("hero-sample-guide").onclick = openInteractiveSampleGuidePdf;
    if (byId("ws-props-btn")) byId("ws-props-btn").onclick = openDocumentPropertiesModal;
    if (byId("btn-shortcuts-help")) byId("btn-shortcuts-help").onclick = openShortcutsHelpModal;
    if (byId("btn-snapshot-tool")) byId("btn-snapshot-tool").onclick = capturePageSnapshotModal;
  }

  async function openInteractiveSampleGuidePdf() {
    const doc = await PDFLib.PDFDocument.create();
    doc.setTitle("EmDoc Enterprise v2.0 — Interactive Evaluation & Feature Guide");
    doc.setAuthor("EmDoc Enterprise Architecture Team");
    doc.setSubject("100% Air-Gapped Desktop PDF Workstation Evaluation");
    doc.setKeywords(["Enterprise", "Air-Gapped", "AES-256", "X.509", "OCR", "PDF/A-2b"]);
    const helv = await doc.embedFont(PDFLib.StandardFonts.Helvetica);
    const bold = await doc.embedFont(PDFLib.StandardFonts.HelveticaBold);
    const cour = await doc.embedFont(PDFLib.StandardFonts.Courier);

    // Page 1: Executive Overview & In-Place Text Edit Sandbox
    const p1 = doc.addPage([612, 792]);
    p1.drawRectangle({ x: 0, y: 716, width: 612, height: 76, color: PDFLib.rgb(0.08, 0.16, 0.36) });
    p1.drawText("EMDOC ENTERPRISE PDF WORKSTATION — v2.0 EVALUATION GUIDE", { x: 42, y: 754, size: 14, font: bold, color: PDFLib.rgb(1, 1, 1) });
    p1.drawText("100% Air-Gapped On-Device PDF Reader, Editor, Neural OCR, X.509 Signer & Redaction Suite", { x: 42, y: 734, size: 9.5, font: helv, color: PDFLib.rgb(0.75, 0.86, 1) });

    p1.drawText("1. Test Direct In-Place PDF Text Editing", { x: 42, y: 676, size: 13, font: bold, color: PDFLib.rgb(0.09, 0.24, 0.58) });
    p1.drawText("Switch to 'Edit Text & Stamps' -> click 'Edit PDF Text' -> click this sentence to edit it directly in-place!", { x: 42, y: 654, size: 10.5, font: helv, color: PDFLib.rgb(0.15, 0.18, 0.24) });
    p1.drawText("Contract Value: $1,450,000.00   |   Effective Date: 2026-12-06   |   Status: DRAFT FOR REVIEW", { x: 42, y: 632, size: 10.5, font: cour, color: PDFLib.rgb(0.1, 0.1, 0.15) });

    p1.drawText("2. Test Smart PII Pattern Redaction & FOIA / GDPR / HIPAA Exemption Codes", { x: 42, y: 584, size: 13, font: bold, color: PDFLib.rgb(0.09, 0.24, 0.58) });
    p1.drawText("Click 'Security & Sign' -> 'Smart PII Redact' to auto-detect and redact the synthetic test items below:", { x: 42, y: 562, size: 10.5, font: helv, color: PDFLib.rgb(0.15, 0.18, 0.24) });
    p1.drawText("Sample SSN: 123-45-6789   |   Sample Card: 4532-0151-1283-0366   |   Email: legal-audit@enterprise.org", { x: 42, y: 540, size: 10, font: cour, color: PDFLib.rgb(0.55, 0.1, 0.18) });
    p1.drawText("Sample Phone: (415) 555-0198   |   Sample Host IPv4: 10.42.118.24", { x: 42, y: 522, size: 10, font: cour, color: PDFLib.rgb(0.55, 0.1, 0.18) });

    // Page 2: Financial Table for Excel (.xlsx) Export + Interactive Form Demo
    const p2 = doc.addPage([612, 792]);
    p2.drawText("3. Sample Structured Financial Table (Test 'Export -> Excel .xlsx')", { x: 42, y: 740, size: 13, font: bold, color: PDFLib.rgb(0.09, 0.24, 0.58) });
    const rows = [
      "Department          Q1 Budget      Q2 Budget      Q3 Actual      Variance",
      "Cloud Security      $320,000       $340,000       $315,000       -7.3%",
      "Legal Discovery     $185,000       $190,000       $182,400       -4.0%",
      "R&D Engineering     $640,000       $680,000       $675,200       -0.7%",
      "Compliance Audit    $140,000       $145,000       $141,000       -2.8%",
    ];
    rows.forEach((r, idx) => {
      p2.drawText(r, { x: 42, y: 706 - idx * 22, size: 10.5, font: idx === 0 ? bold : cour, color: PDFLib.rgb(0.1, 0.12, 0.18) });
    });

    const form = doc.getForm();
    p2.drawText("4. Sample Interactive AcroForm Fields", { x: 42, y: 560, size: 13, font: bold, color: PDFLib.rgb(0.09, 0.24, 0.58) });
    p2.drawText("Reviewer Name:", { x: 42, y: 526, size: 10.5, font: helv });
    const tf = form.createTextField("Reviewer_Name");
    tf.setText("Authorized Enterprise Reviewer");
    tf.addToPage(p2, { x: 145, y: 518, width: 240, height: 22 });

    const bytes = await doc.save();
    await B.loadTabFromBytes("", "EmDoc_Enterprise_2.0_Evaluation_Guide.pdf", bytes, 0);
    B.showToast("Opened interactive 2-page Enterprise Evaluation & Feature Guide!");
  }

  async function openDocumentPropertiesModal() {
    const t = B.activeTab();
    if (!t) return B.showToast("Open a PDF first to inspect properties & metadata");
    const doc = await PDFLib.PDFDocument.load(t.bytes, { ignoreEncryption: true });
    const hashBuf = await crypto.subtle.digest("SHA-256", t.bytes);
    const shaHex = Array.from(new Uint8Array(hashBuf)).map((b) => b.toString(16).padStart(2, "0")).join("");

    B.showModal(
      "Document Properties, Metadata & Cryptographic SHA-256",
      `
      <div style="padding:8px 10px;background:var(--bg);border-radius:6px;font-size:11px;font-family:Consolas,monospace;word-break:break-all;">
        <div><strong>File Size:</strong> ${B.formatBytes(t.bytes.byteLength)} • <strong>Pages:</strong> ${t.pageCount} • <strong>Encrypted:</strong> ${t.wasEncrypted ? "AES-256 Protected" : "No"}</div>
        <div style="color:var(--success);margin-top:3px;"><strong>SHA-256:</strong> ${shaHex}</div>
      </div>
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;">
        <div class="field-row"><label>Title:</label><input id="md-title" value="${B.escapeHtml(doc.getTitle() || "")}" /></div>
        <div class="field-row"><label>Author:</label><input id="md-author" value="${B.escapeHtml(doc.getAuthor() || "")}" /></div>
        <div class="field-row"><label>Subject:</label><input id="md-subject" value="${B.escapeHtml(doc.getSubject() || "")}" /></div>
        <div class="field-row"><label>Keywords:</label><input id="md-kw" value="${B.escapeHtml(doc.getKeywords() || "")}" /></div>
        <div class="field-row"><label>Creator:</label><input id="md-creator" value="${B.escapeHtml(doc.getCreator() || "EmDoc Enterprise 2.0")}" /></div>
        <div class="field-row"><label>Producer:</label><input id="md-prod" value="${B.escapeHtml(doc.getProducer() || "")}" /></div>
      </div>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Apply Metadata",
          primary: true,
          onClick: async (close) => {
            const title = document.getElementById("md-title").value;
            const author = document.getElementById("md-author").value;
            const subject = document.getElementById("md-subject").value;
            const kw = document.getElementById("md-kw").value.split(",").map((s) => s.trim()).filter(Boolean);
            const creator = document.getElementById("md-creator").value;
            const prod = document.getElementById("md-prod").value;
            close();
            await B.mutatePdfStructure(t, async (d) => {
              d.setTitle(title); d.setAuthor(author); d.setSubject(subject); d.setKeywords(kw); d.setCreator(creator); d.setProducer(prod);
            }, "Updated PDF Info dictionary metadata");
          },
        },
      ]
    );
  }

  function openShortcutsHelpModal() {
    const pairs = [
      ["Ctrl + K", "Command Palette (40+ Actions)"],
      ["Ctrl + O / Ctrl + N", "Open PDF / New Template"],
      ["Ctrl + S / Ctrl + Shift + S", "Save / Save As"],
      ["Ctrl + F", "Find, Replace & Redact Bar"],
      ["Ctrl + D", "Document Properties & SHA-256"],
      ["Ctrl + Z / Ctrl + Y", "Undo / Redo (40-Step Stack)"],
      ["Ctrl + Alt + D", "Cycle Smart Dark / Sepia / E-Ink"],
      ["Ctrl + Alt + S", "Toggle Dual-Pane Split View"],
      ["Ctrl + Shift + M", "Copy Page as Clean Markdown"],
      ["Space + Drag", "Smooth Hand-Pan Across Page"],
      ["Alt + Left / Right", "Back / Forward Jump History"],
      ["Delete / Arrow Keys", "Delete / Nudge Selected Element"],
      ["Ctrl + L / F11", "Full-Screen Presentation Mode"],
      ["Ctrl + P", "Crisp Vector Multi-Page Print"],
    ];
    const html = pairs.map(([k, d]) => `<div style="display:flex;justify-content:space-between;padding:5px 8px;background:var(--bg);border-radius:5px;font-size:11.5px;"><span>${B.escapeHtml(d)}</span><span class="kbd">${B.escapeHtml(k)}</span></div>`).join("");
    B.showModal("Master Keyboard Shortcuts Reference", `<div style="display:grid;grid-template-columns:1fr 1fr;gap:6px;">${html}</div>`, [{ label: "Done", primary: true, onClick: (c) => c() }]);
  }

  async function capturePageSnapshotModal() {
    const t = B.activeTab();
    if (!t) return B.showToast("Open a PDF first to capture a high-DPI page snapshot");
    const p = await t.pdfJsDoc.getPage(t.currentPage + 1);
    const vp = p.getViewport({ scale: 2.5 });
    const c = document.createElement("canvas");
    c.width = Math.round(vp.width); c.height = Math.round(vp.height);
    await p.render({ canvasContext: c.getContext("2d"), viewport: vp }).promise;
    const dataUrl = c.toDataURL("image/png");
    B.showModal(
      `High-DPI Page Snapshot — Page ${t.currentPage + 1} (${c.width}×${c.height} px)`,
      `<div style="text-align:center;"><img src="${dataUrl}" style="max-height:310px;max-width:100%;border-radius:6px;border:1px solid var(--border);" /></div>`,
      [
        { label: "Close", onClick: (cl) => cl() },
        {
          label: "Copy PNG to Clipboard",
          onClick: async (cl) => {
            try {
              const blob = await fetch(dataUrl).then((r) => r.blob());
              await navigator.clipboard.write([new ClipboardItem({ "image/png": blob })]);
              B.showToast("Copied 180 DPI PNG snapshot to clipboard!");
            } catch (_) {}
            cl();
          },
        },
        {
          label: "Save PNG File…",
          primary: true,
          onClick: async (cl) => {
            const bytes = new Uint8Array(await fetch(dataUrl).then((r) => r.arrayBuffer()));
            await fetch(`/api/file/save-bytes?saveAs=1&defaultName=${encodeURIComponent(`Snapshot_Page_${t.currentPage + 1}.png`)}&token=${encodeURIComponent(B.TOKEN)}`, { method: "POST", body: bytes });
            cl();
            B.showToast("Saved high-DPI PNG snapshot");
          },
        },
      ]
    );
  }

  function getPaletteCommands() {
    return [
      { name: "Open Interactive Evaluation & Feature Guide PDF", kbd: "", run: () => openInteractiveSampleGuidePdf() },
      { name: "Run Offline Multi-Language Neural OCR…", kbd: "", run: () => openOfflineOcrModal() },
      { name: "Export to Word (.docx), Excel (.xlsx), PowerPoint (.pptx)…", kbd: "", run: () => openExportStudioModal() },
      { name: "Save ISO 19005-2 PDF/A-2b Archival Copy…", kbd: "", run: () => exportPdfAFlow() },
      { name: "Sign with Cryptographic X.509 / ECDSA-P256 Digital ID…", kbd: "", run: () => openDigitalSignatureModal(B.activeTab()) },
      { name: "Smart PII Pattern Redaction (SSN / Cards / Emails + FOIA)…", kbd: "", run: () => openSmartPiiModal(B.activeTab()) },
      { name: "Passwords, AES-256, Change Password & Unlock Studio…", kbd: "", run: () => openPasswordStudioModal(B.activeTab()) },
      { name: "PDF/UA Accessibility, Space Audit & XRef Repair…", kbd: "", run: () => openPreflightModal() },
      { name: "Embedded File Attachments & PDF Portfolio…", kbd: "", run: () => openAttachmentsModal() },
      { name: "Multi-File Enterprise Batch Pipeline Processor…", kbd: "", run: () => openBatchPipelineModal() },
      { name: "Dual Visual Pixel-Diff + Semantic Clause Compare…", kbd: "", run: () => openDualCompareModal() },
      { name: "Poster / Blueprint 2×2 & 3×3 Tile Split…", kbd: "", run: () => openPosterTileModal() },
      { name: "Granular Hidden-Data & Metadata Sanitizer…", kbd: "", run: () => openGranularSanitizerModal() },
      { name: "Document Properties, Metadata & SHA-256 Digest…", kbd: "Ctrl+D", run: () => openDocumentPropertiesModal() },
      { name: "Capture High-DPI Page Snapshot PNG…", kbd: "", run: () => capturePageSnapshotModal() },
      { name: "Google Chrome & Microsoft Edge PDF Extension Setup…", kbd: "", run: () => openBrowserExtensionModal() },
      { name: "Keyboard Shortcuts Cheat-Sheet…", kbd: "Ctrl+/", run: () => openShortcutsHelpModal() },
    ];
  }

  window.EmDocSuite = {
    registerEnterpriseSuite,
    bindEnterpriseEvents,
    renderContextualBar,
    attachOverlayEvents,
    drawOverlayForPage,
    renderInspector,
    handleBrowserCompanionLink,
    importDroppedAnnotationFile,
    openBrowserExtensionModal,
    openInteractiveSampleGuidePdf,
    openDocumentPropertiesModal,
    openShortcutsHelpModal,
    getPaletteCommands,
  };
})();
