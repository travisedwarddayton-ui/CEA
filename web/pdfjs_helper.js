/**
 * PDF.js Helper for rendering PDFs with bounding box overlays
 */

let pdfDoc = null;
let currentPage = 1;

/**
 * Load PDF and render first page with bounding boxes
 */
window.loadPdfWithBoxes = async function(canvasId, overlayId, pdfUrl, scale, entities) {
  try {
    console.log('Loading PDF from:', pdfUrl);
    console.log('Entities to draw:', entities.length);

    // Load PDF using PDF.js
    const loadingTask = pdfjsLib.getDocument(pdfUrl);
    pdfDoc = await loadingTask.promise;
    
    console.log('PDF loaded successfully:', pdfDoc.numPages, 'pages');
    
    // Notify Flutter about successful load
    if (window.onPdfLoaded) {
      window.onPdfLoaded(pdfDoc.numPages);
    }
    
    // Render first page
    await renderPdfPage(canvasId, overlayId, 1, scale, entities);
    
  } catch (error) {
    // Suppress RenderingCancelledException
    if (error && error.name === 'RenderingCancelledException') {
      console.log('PDF load cancelled (suppressed)');
      return; // Don't report as error
    }
    console.error('Error loading PDF:', error);
    if (window.onPdfError) {
      window.onPdfError(error.message || 'Unknown error');
    }
  }
};

/**
 * Wait for canvas elements to be available in DOM
 */
function waitForCanvasElements(canvasId, overlayId, maxRetries = 20, delayMs = 100) {
  return new Promise((resolve, reject) => {
    let retries = 0;
    
    const checkElements = () => {
      const canvas = document.getElementById(canvasId);
      const overlayCanvas = document.getElementById(overlayId);
      
      if (canvas && overlayCanvas) {
        console.log('✅ Canvas elements found after', retries, 'retries');
        resolve({ canvas, overlayCanvas });
      } else if (retries >= maxRetries) {
        console.error('❌ Canvas elements not found after', maxRetries, 'retries');
        console.error('   Looking for:', canvasId, overlayId);
        console.error('   Available canvas elements:', Array.from(document.querySelectorAll('[id*="canvas"]')).map(e => e.id));
        reject(new Error(`Canvas elements not found: ${canvasId} ${overlayId}`));
      } else {
        retries++;
        setTimeout(checkElements, delayMs);
      }
    };
    
    checkElements();
  });
}

/**
 * Render specific page with bounding boxes
 */
window.renderPdfPage = async function(canvasId, overlayId, pageNumber, scale, entities) {
  try {
    if (!pdfDoc) {
      throw new Error('PDF not loaded');
    }

    console.log('Rendering page:', pageNumber, 'at scale:', scale);
    console.log('Looking for canvas elements:', canvasId, overlayId);
    
    // Get page
    const page = await pdfDoc.getPage(pageNumber);
    const viewport = page.getViewport({ scale: scale });
    
    // Wait for canvas elements to be available in DOM
    const { canvas, overlayCanvas } = await waitForCanvasElements(canvasId, overlayId);
    
    console.log('PDF viewport size:', viewport.width, 'x', viewport.height);
    
    // Set canvas internal dimensions to match viewport exactly
    canvas.width = viewport.width;
    canvas.height = viewport.height;
    overlayCanvas.width = viewport.width;
    overlayCanvas.height = viewport.height;
    
    console.log('Canvas internal dimensions:', viewport.width, 'x', viewport.height);
    
    // CRITICAL FIX: The overlay canvas CSS size is 0x0 because absolute positioning breaks the layout
    // Solution: Copy the exact CSS dimensions from the PDF canvas to the overlay
    
    // Wait a moment for the PDF canvas to get its CSS size from the browser layout engine
    await new Promise(resolve => setTimeout(resolve, 50));
    
    // Get the actual rendered CSS size of the PDF canvas
    const canvasRect = canvas.getBoundingClientRect();
    const canvasComputedStyle = window.getComputedStyle(canvas);
    
    console.log('PDF canvas CSS size:', canvasComputedStyle.width, 'x', canvasComputedStyle.height);
    console.log('PDF canvas bounding rect:', canvasRect.width, 'x', canvasRect.height);
    
    // Copy the EXACT CSS dimensions to the overlay
    overlayCanvas.style.width = canvasComputedStyle.width;
    overlayCanvas.style.height = canvasComputedStyle.height;
    
    // Verify overlay got the size
    const overlayComputedStyle = window.getComputedStyle(overlayCanvas);
    console.log('Overlay CSS size (after sync):', overlayComputedStyle.width, 'x', overlayComputedStyle.height);
    console.log('PDF canvas internal:', canvas.width, 'x', canvas.height);
    console.log('Overlay internal:', overlayCanvas.width, 'x', overlayCanvas.height);
    
    // Render PDF page to canvas
    const context = canvas.getContext('2d');
    const renderContext = {
      canvasContext: context,
      viewport: viewport
    };
    
    // Cancel any ongoing render operations to prevent canvas conflicts
    if (window.currentRenderTask) {
      try {
        console.log('Cancelling previous render task...');
        window.currentRenderTask.cancel();
        window.currentRenderTask = null;
        // Wait a moment for cancellation to complete
        await new Promise(resolve => setTimeout(resolve, 100));
      } catch (e) {
        console.log('Previous render task cancellation:', e.name);
        // Ignore cancellation errors - they're expected
      }
    }
    
    // Start new render and store the task
    try {
      window.currentRenderTask = page.render(renderContext);
      await window.currentRenderTask.promise;
      window.currentRenderTask = null;
      console.log('✅ PDF page rendered successfully');
    } catch (renderError) {
      window.currentRenderTask = null;
      if (renderError.name === 'RenderingCancelledException') {
        console.log('Render was cancelled (expected behavior)');
        // Return early - don't try to draw boxes on cancelled render
        return;
      } else {
        throw renderError;
      }
    }
    
    // Filter entities for current page only
    const pageEntities = entities.filter(e => e.page === pageNumber);
    console.log(`Filtered entities: ${pageEntities.length} out of ${entities.length} for page ${pageNumber}`);
    
    // Draw bounding boxes on overlay for current page only
    drawBoundingBoxes(overlayCanvas, pageEntities, viewport.width, viewport.height);
    console.log('✅ Bounding boxes drawn:', pageEntities.length);
    
  } catch (error) {
    // Suppress RenderingCancelledException at this level too
    if (error && error.name === 'RenderingCancelledException') {
      console.log('Render cancelled at outer level (suppressed)');
      return; // Don't throw
    }
    console.error('❌ Error rendering page:', error);
    throw error;
  }
};

/**
 * Draw bounding boxes on overlay canvas
 */
function drawBoundingBoxes(canvas, entities, pageWidth, pageHeight) {
  const ctx = canvas.getContext('2d');
  
  // Clear previous drawings
  ctx.clearRect(0, 0, canvas.width, canvas.height);
  
  console.log('Drawing boxes on canvas:', canvas.width, 'x', canvas.height);
  console.log('Page dimensions:', pageWidth, 'x', pageHeight);
  
  // Draw each bounding box
  entities.forEach((entity, index) => {
    // Convert normalized coordinates (0-1) to pixel coordinates
    // Document AI uses: top-left = (x1, y1), bottom-right = (x2, y2)
    const x = Math.round(entity.x1 * pageWidth);
    const y = Math.round(entity.y1 * pageHeight);
    const width = Math.round((entity.x2 - entity.x1) * pageWidth);
    const height = Math.round((entity.y2 - entity.y1) * pageHeight);
    
    // Debug first box
    if (index === 0) {
      console.log('First box coordinates:');
      console.log('  Normalized:', entity.x1, entity.y1, '->', entity.x2, entity.y2);
      console.log('  Pixels:', x, y, '->', x + width, y + height);
      console.log('  Size:', width, 'x', height);
    }
    
    // Determine color based on confidence
    let color;
    if (entity.confidence >= 0.9) {
      color = { fill: 'rgba(76, 175, 80, 0.2)', stroke: 'rgb(76, 175, 80)' }; // Green
    } else if (entity.confidence >= 0.7) {
      color = { fill: 'rgba(255, 152, 0, 0.2)', stroke: 'rgb(255, 152, 0)' }; // Orange
    } else {
      color = { fill: 'rgba(244, 67, 54, 0.2)', stroke: 'rgb(244, 67, 54)' }; // Red
    }
    
    // Draw filled rectangle
    ctx.fillStyle = color.fill;
    ctx.fillRect(x, y, width, height);
    
    // Draw border
    ctx.strokeStyle = color.stroke;
    ctx.lineWidth = 2;
    ctx.strokeRect(x, y, width, height);
    
    // Draw label if text is available (but only if box is large enough)
    if (entity.text && entity.text.length > 0 && height > 20) {
      ctx.font = '11px Arial';
      
      // Measure text for background
      const textMetrics = ctx.measureText(entity.text);
      const textHeight = 14;
      const padding = 4;
      
      // Position label above box if there's space, otherwise inside
      let labelY = y - 4;
      let bgY = y - textHeight - padding - 2;
      
      if (bgY < 0) {
        // Not enough space above, put inside
        labelY = y + textHeight;
        bgY = y + 2;
      }
      
      // Draw background for label
      ctx.fillStyle = 'rgba(255, 255, 255, 0.95)';
      ctx.fillRect(x, bgY, textMetrics.width + padding * 2, textHeight + padding);
      
      // Draw text
      ctx.fillStyle = color.stroke;
      ctx.fillText(entity.text, x + padding, labelY);
    }
  });
  
  console.log('Drew', entities.length, 'bounding boxes');
}

/**
 * Highlight a specific field's bounding box (for validation failures)
 */
window.highlightValidationField = function(canvasId, overlayId, pageNumber, boundingBox, scale) {
  try {
    console.log('Highlighting validation field:', boundingBox, 'on page:', pageNumber);
    
    const overlayCanvas = document.getElementById(overlayId);
    if (!overlayCanvas) {
      console.error('Overlay canvas not found:', overlayId);
      return;
    }
    
    const ctx = overlayCanvas.getContext('2d');
    const pageWidth = overlayCanvas.width;
    const pageHeight = overlayCanvas.height;
    
    // Convert normalized coordinates (0-1) to pixel coordinates
    const x = Math.round(boundingBox.x1 * pageWidth);
    const y = Math.round(boundingBox.y1 * pageHeight);
    const width = Math.round((boundingBox.x2 - boundingBox.x1) * pageWidth);
    const height = Math.round((boundingBox.y2 - boundingBox.y1) * pageHeight);
    
    console.log('Highlight pixel coordinates:', x, y, width, height);
    
    // Draw pulsing red highlight box
    let pulseCount = 0;
    const maxPulses = 3;
    const pulseDuration = 500; // milliseconds per pulse
    
    function drawPulse() {
      if (pulseCount >= maxPulses) {
        return; // Stop after 3 pulses
      }
      
      const progress = (Date.now() % pulseDuration) / pulseDuration;
      const alpha = 0.3 + (Math.sin(progress * Math.PI * 2) * 0.3);
      
      // Clear just the highlight area (add padding)
      const padding = 10;
      ctx.clearRect(x - padding, y - padding, width + padding * 2, height + padding * 2);
      
      // Redraw the normal bounding boxes for this area would be complex,
      // so instead we just draw over them temporarily
      
      // Draw thick pulsing red border
      ctx.strokeStyle = `rgba(255, 0, 0, ${alpha})`;
      ctx.lineWidth = 4;
      ctx.setLineDash([8, 4]); // Dashed line
      ctx.strokeRect(x, y, width, height);
      
      // Draw semi-transparent red fill
      ctx.fillStyle = `rgba(255, 0, 0, ${alpha * 0.3})`;
      ctx.fillRect(x, y, width, height);
      
      // Draw corners for emphasis
      const cornerSize = 15;
      ctx.strokeStyle = `rgba(255, 0, 0, ${alpha * 1.5})`;
      ctx.lineWidth = 3;
      ctx.setLineDash([]); // Solid line for corners
      
      // Top-left corner
      ctx.beginPath();
      ctx.moveTo(x, y + cornerSize);
      ctx.lineTo(x, y);
      ctx.lineTo(x + cornerSize, y);
      ctx.stroke();
      
      // Top-right corner
      ctx.beginPath();
      ctx.moveTo(x + width - cornerSize, y);
      ctx.lineTo(x + width, y);
      ctx.lineTo(x + width, y + cornerSize);
      ctx.stroke();
      
      // Bottom-left corner
      ctx.beginPath();
      ctx.moveTo(x, y + height - cornerSize);
      ctx.lineTo(x, y + height);
      ctx.lineTo(x + cornerSize, y + height);
      ctx.stroke();
      
      // Bottom-right corner
      ctx.beginPath();
      ctx.moveTo(x + width - cornerSize, y + height);
      ctx.lineTo(x + width, y + height);
      ctx.lineTo(x + width, y + height - cornerSize);
      ctx.stroke();
      
      // Continue pulsing
      if (progress < 0.99) {
        requestAnimationFrame(drawPulse);
      } else {
        pulseCount++;
        if (pulseCount < maxPulses) {
          requestAnimationFrame(drawPulse);
        } else {
          // After pulses, draw a permanent highlight (less intense)
          ctx.clearRect(x - padding, y - padding, width + padding * 2, height + padding * 2);
          ctx.strokeStyle = 'rgba(255, 0, 0, 0.8)';
          ctx.lineWidth = 3;
          ctx.setLineDash([6, 3]);
          ctx.strokeRect(x, y, width, height);
          ctx.fillStyle = 'rgba(255, 0, 0, 0.15)';
          ctx.fillRect(x, y, width, height);
        }
      }
    }
    
    // Start the pulsing animation
    drawPulse();
    
    console.log('✅ Highlight animation started');
    
  } catch (error) {
    console.error('❌ Error highlighting field:', error);
  }
};

/**
 * Clear all highlights and redraw original bounding boxes
 */
window.clearValidationHighlights = function(canvasId, overlayId, pageNumber, scale, entities) {
  console.log('Clearing validation highlights');
  // Simply re-render the current page to restore original boxes
  if (pdfDoc) {
    renderPdfPage(canvasId, overlayId, pageNumber, scale, entities);
  }
};

console.log('PDF.js helper loaded successfully');
