.PHONY: init validate up down ps logs test reload

init:
	./scripts/init.sh

validate:
	./scripts/validate.sh

up:
	docker compose up -d

down:
	docker compose down

ps:
	docker compose ps

logs:
	docker compose logs -f

test:
	./scripts/test-stack.sh

reload:
	curl -X POST http://127.0.0.1:9090/-/reload
