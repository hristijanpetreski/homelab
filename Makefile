# Homelab orchestration. Run `make help`.
#
#   make up                 start every stack
#   make down               stop every stack
#   make up STACK=immich    act on a single stack
#   make logs STACK=caddy   follow logs of one stack

STACKS ?= immich jellyfin vaultwarden home-assistant caddy
STACK  ?=
TARGETS := $(if $(STACK),$(STACK),$(STACKS))
# Stop in reverse order (proxy first)
REVERSED := $(if $(STACK),$(STACK),$(shell printf '%s\n' $(STACKS) | tac))

# Shared network every web-facing service joins so Caddy can reach it by name.
# Fixed subnet so the gateway (172.30.0.1) is a stable address for host-network
# services (Home Assistant). Keep in sync with caddy/ and home-assistant/ config.
PROXY_NETWORK := proxy
PROXY_SUBNET  := 172.30.0.0/24

DC = docker compose --project-directory $(1) -f $(1)/compose.yml

.DEFAULT_GOAL := help
.PHONY: network help up down restart pull update ps logs config

help: ## Show this help
	@grep -E '^[a-z]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  \033[36m%-10s\033[0m %s\n", $$1, $$2}'
	@printf "\nStacks: %s\nUse STACK=<name> to target one.\n" "$(STACKS)"

network: ## Create the shared proxy network if missing
	@docker network inspect $(PROXY_NETWORK) >/dev/null 2>&1 || \
		{ echo "==> creating network $(PROXY_NETWORK)"; docker network create --subnet $(PROXY_SUBNET) $(PROXY_NETWORK); }

up: network ## Start stacks (detached)
	@for s in $(TARGETS); do echo "==> up $$s"; $(call DC,$$s) up -d || exit 1; done

down: ## Stop stacks (data is kept)
	@for s in $(REVERSED); do echo "==> down $$s"; $(call DC,$$s) down || exit 1; done

restart: ## Restart stacks
	@for s in $(TARGETS); do echo "==> restart $$s"; $(call DC,$$s) restart || exit 1; done

pull: ## Pull newer images
	@for s in $(TARGETS); do echo "==> pull $$s"; $(call DC,$$s) pull || exit 1; done

update: pull up ## Pull images, then recreate changed containers
	@docker image prune -f

ps: ## Show container status
	@./scripts/ps.sh $(TARGETS)

logs: ## Follow logs (best with STACK=<name>)
	@for s in $(TARGETS); do $(call DC,$$s) logs -f --tail=100; done

config: ## Validate compose files and .env interpolation
	@for s in $(TARGETS); do echo "==> check $$s"; $(call DC,$$s) config -q || exit 1; done
