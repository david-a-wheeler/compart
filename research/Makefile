# Pretty HTML + PDF from sandbox-survey.md.
#
# Pandoc has no built-in PDF writer; it shells out to an external engine.
# This defaults to weasyprint (renders the same survey.css as the HTML, so
# the two stay consistent). Override per-build, e.g.:  make PDF_ENGINE=xelatex
#
# Install the PDF engine once (needs sudo; run yourself):
#   sudo apt install weasyprint          # lightweight, CSS-based
#   # or, for formal LaTeX typography:   sudo apt install texlive-xetex texlive-latex-extra
#
# The document supplies its own title (an H1) and its own "Contents" section,
# so we don't pass --toc; doing so would duplicate what's already in the
# document. We pass --metadata pagetitle, not --metadata title: pandoc's
# default template renders a visible title block (a <header> holding an <h1>)
# from the title variable, which would duplicate the document's own H1, while
# pagetitle sets only the <title> tag (browser tab, PDF metadata) and leaves
# the body alone. Without it pandoc would use the bare filename.
#
# The PDF build prints two warnings from WeasyPrint about `gap: min(...)` and
# `overflow-x: auto`. They come from a tiny stylesheet pandoc embeds itself for
# the weasyprint engine (its div.columns/div.column rules), not from
# survey.css. WeasyPrint doesn't support those properties, but this survey uses
# neither, so the warnings are harmless; suppressing them would mean overriding
# pandoc's default template for no gain.
PANDOC     ?= pandoc
PDF_ENGINE ?= weasyprint
SRC := sandbox-survey.md
TITLE := Survey: sandboxing systems for AI agents
CSS := survey.css
HTML := sandbox-survey.html
PDF := sandbox-survey.pdf

.PHONY: all html pdf clean
all: html pdf

html: $(HTML)
pdf:  $(PDF)

$(HTML): $(SRC) $(CSS)
	$(PANDOC) $(SRC) --standalone --embed-resources --metadata pagetitle="$(TITLE)" --css=$(CSS) -o $@

# The PDF uses a page size that prints unscaled on both A4 and US
# letter (210 mm x 279.4 mm; see the @page rule in survey.css). The
# reasoning and how to override: https://dwheeler.com/essays/document-shared-area.html
$(PDF): $(SRC) $(CSS)
	$(PANDOC) $(SRC) --pdf-engine=$(PDF_ENGINE) --metadata pagetitle="$(TITLE)" --css=$(CSS) -o $@

clean:
	rm -f $(HTML) $(PDF)