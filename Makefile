# Top-level targets. Run `make check` before every commit.
PDFLATEX = pdflatex -interaction=nonstopmode -halt-on-error
.PHONY: all lean check test-integrity pdf clean-pdf cache
all: check pdf

cache:            ## fetch prebuilt Mathlib oleans (run after clone or Mathlib bump)
	lake exe cache get

lean:
	lake build

check:            ## build + all integrity rules (see CLAUDE.md)
	./scripts/check_integrity.sh

test-integrity:   ## negative tests of the integrity tooling (clean worktree, ~2 min)
	./scripts/test_integrity.sh

pdf: manuscript/main.pdf

manuscript/main.pdf: manuscript/*.tex manuscript/chapters/*.tex manuscript/refs.bib
	cd manuscript && $(PDFLATEX) main.tex >/dev/null || { grep -A3 '^!' main.log; exit 1; }
	cd manuscript && bibtex -terse main
	cd manuscript && $(PDFLATEX) main.tex >/dev/null && $(PDFLATEX) main.tex >/dev/null
	@grep -E 'undefined|Output written' manuscript/main.log || true

clean-pdf:
	cd manuscript && rm -f *.aux chapters/*.aux *.log *.out *.toc *.bbl *.blg main.pdf
