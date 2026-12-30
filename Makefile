.PHONY: help check up down update logs vpn-check
.DEFAULT_GOAL := help

help:
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*## "}; {printf "%-12s %s\n", $$1, $$2}'

CONFIG = docker compose --env-file .env.example --profile admin --profile metrics
check: ## Validate every compose combination (needs no Docker daemon)
	$(CONFIG) -f compose.yaml config -q
	$(CONFIG) -f compose.yaml -f compose.nordvpn.yaml config -q
	$(CONFIG) -f compose.yaml -f compose.gpu.yaml config -q
	$(CONFIG) -f compose.yaml -f compose.nordvpn.yaml -f compose.gpu.yaml config -q
	sh -n scripts/transmission-port.sh

up: ## Start or apply changes
	docker compose up -d --remove-orphans

down: ## Stop and remove the containers (data stays)
	docker compose down

update: ## Pull new images and restart what changed
	docker compose pull
	docker compose up -d --remove-orphans

logs: ## Follow the logs
	docker compose logs -f --tail=100

vpn-check: ## Compare the VM's public IP with the downloaders' (must differ)
	@h=$$(curl -fsSm 15 https://ipinfo.io/ip) && v=$$(docker compose exec -T transmission curl -fsSm 15 https://ipinfo.io/ip) && \
	echo "VM: $$h   Transmission: $$v" && test "$$h" != "$$v"
