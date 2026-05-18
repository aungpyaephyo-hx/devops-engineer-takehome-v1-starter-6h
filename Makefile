# HydraX DevOps Engineer take-home v1 6h starter — Makefile

SHELL := /bin/bash

LANG := $(shell if [ -d service/python ]; then echo python; elif [ -d service/typescript ]; then echo typescript; else echo unknown; fi)
SVC_DIR := service/$(LANG)

.PHONY: help up down logs ps test lint migrate build docker-build fmt validate plan apply destroy clean

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-18s %s\n", $$1, $$2}'

# --- Local dev loop ---

up: ## Bring up Postgres + the service via docker compose
	docker compose up -d --build
	@echo "Service should be on http://localhost:8080 — try: curl localhost:8080/healthz"

down: ## Tear down docker compose
	docker compose down -v

logs: ## Tail service logs
	docker compose logs -f service

ps: ## docker compose ps
	docker compose ps

# --- Service-level targets ---

test: ## Run unit tests
ifeq ($(LANG),python)
	cd $(SVC_DIR) && pip install -r requirements-dev.txt && pytest -v
else ifeq ($(LANG),typescript)
	cd $(SVC_DIR) && npm ci && npm test
else
	@echo "service/ not detected"; exit 1
endif

lint: ## Run linters
ifeq ($(LANG),python)
	cd $(SVC_DIR) && pip install -r requirements-dev.txt && ruff check .
else ifeq ($(LANG),typescript)
	cd $(SVC_DIR) && npm ci && npm run typecheck
else
	@echo "service/ not detected"; exit 1
endif

migrate: ## Apply database migrations (against the docker-compose Postgres)
	@PGPASSWORD=dev psql -h localhost -U dev -d messages -f $(SVC_DIR)/migrations/0001_init.sql

docker-build: ## Build the service container
	docker build -t messages-service:local $(SVC_DIR)
	@echo "Built. Run: docker run --rm -it messages-service:local id"

# --- Terraform ---

fmt: ## terraform fmt
	cd infra && terraform fmt -recursive

validate: ## terraform init -backend=false + validate
	cd infra && terraform init -backend=false && terraform validate

plan: ## terraform plan (needs AWS creds + terraform.tfvars)
	cd infra && terraform init && terraform plan -var-file=terraform.tfvars

apply: ## terraform apply (manual review required)
	cd infra && terraform init && terraform apply -var-file=terraform.tfvars

destroy: ## terraform destroy
	cd infra && terraform destroy -var-file=terraform.tfvars

clean: ## Remove local artefacts
	rm -rf infra/.terraform infra/.terraform.lock.hcl
	docker compose down -v 2>/dev/null || true
