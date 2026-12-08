# The course's make commands live in each chapter's own Makefile (Chapters 07-18), not here.
# This file only catches "make <target>" run from the top folder and says where to go.

.DEFAULT_GOAL := help
.PHONY: help

help:
	@echo ""
	@echo "  You are in the top folder of the course. There are no make commands here."
	@echo "  Go into a chapter folder first, for example:"
	@echo ""
	@echo "      cd chapter-10-kubernetes"
	@echo "      make help"
	@echo ""
	@echo "  Chapters 07-18 each have their own Makefile. Chapters 01-06 don't use make."
	@echo ""

%:
	@echo ""
	@echo "  'make $@' doesn't work from the top folder of the course."
	@echo "  Go into the chapter that uses it, then run it again. For example:"
	@echo ""
	@echo "      cd chapter-10-kubernetes"
	@echo "      make $@"
	@echo ""
	@echo "  Not sure which chapter? Run: grep -l '^$@:' chapter-*/Makefile"
	@echo ""
	@exit 1
