MODULES := $(wildcard modules/*)
ENVS    := $(wildcard environments/*)
DIRS    := $(MODULES) $(ENVS)

.PHONY: all fmt init validate lint test plan-check-test

all: fmt validate lint test plan-check-test

fmt:
	terraform fmt -check -recursive

init:
	@for d in $(DIRS); do terraform -chdir=$$d init -backend=false -input=false >/dev/null || exit 1; done

validate: init
	@for d in $(DIRS); do echo "validate $$d"; terraform -chdir=$$d validate || exit 1; done

lint:
	tflint --recursive --config="$(CURDIR)/.tflint.hcl"

test: init
	@for d in $(DIRS); do echo "test $$d"; terraform -chdir=$$d test || exit 1; done

plan-check-test:
	python3 -m unittest discover -s scripts/tests
