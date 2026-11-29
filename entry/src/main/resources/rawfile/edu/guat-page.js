// Traverse only accessible, visible documents. Never fetch or rewrite school pages.
function collectGuatPage() {
    function visible(node) {
        if (!node || !node.isConnected || !node.getClientRects().length) return false;
        var box = node.getBoundingClientRect();
        if (box.width <= 0 || box.height <= 0) return false;
        for (var current = node; current; current = current.parentElement) {
            var style = node.ownerDocument.defaultView.getComputedStyle(current);
            if (current.hidden || style.display === 'none' || style.visibility === 'hidden' ||
                style.visibility === 'collapse' || Number(style.opacity) === 0 ||
                style.getPropertyValue('content-visibility') === 'hidden') return false;
        }
        return true;
    }
    function visibleDocument(doc) {
        for (var current = doc; current !== document;) {
            var frame = current.defaultView && current.defaultView.frameElement;
            if (!frame || !visible(frame)) return false;
            current = frame.ownerDocument;
        }
        return true;
    }
    var documents = [];
    function visit(doc, depth) {
        if (!doc || depth > 8 || documents.length >= 64 || documents.indexOf(doc) >= 0 || !visibleDocument(doc)) return;
        documents.push(doc);
        Array.from(doc.querySelectorAll('iframe,frame')).forEach(function(frame) {
            if (!visible(frame)) return;
            try { if (frame.contentDocument) visit(frame.contentDocument, depth + 1); } catch (_) { /* Cross-origin documents are not readable. */ }
        });
    }
    visit(document, 0);
    var result = collectGuatTimetable(documents, function(element) {
        return visible(element) && visibleDocument(element.ownerDocument);
    });
    var text = JSON.stringify(result);
    if (text.length > 1000000 || new TextEncoder().encode(text).byteLength > 1000000) {
        throw new Error('课表内容过大，请仅打开当前学期二维表');
    }
    return text;
}
