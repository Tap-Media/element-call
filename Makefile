.PHONY: deps build

# Colors for console output
BLUE = \033[34m
GREEN = \033[32m
RED = \033[31m
RESET = \033[0m

GIT_COMMIT_HASH=$(shell git rev-parse HEAD)
GIT_COMMIT_HASH_SHORT=$(shell git rev-parse --short HEAD)
# AWS information
AWS_ACCOUNT_ID=767828741221
AWS_REGION=ap-southeast-1
ECR_NAMESPACE=element
# Application information
APP_NAME=element-call-client
DOCKER_TAG=latest

deps:
	@echo "$(BLUE)Setting up dependencies...$(RESET)"
	@corepack enable
	@CI=true yarn
	@yarn build

build: deps
	@echo "$(BLUE)Building the Docker image...$(RESET)"
	@docker build -f Dockerfile -t ${APP_NAME}:${DOCKER_TAG} .

ecr-login:
# 	Ensure you have the AWS CLI installed and configured with the necessary permissions
	@echo "$(BLUE)Logging in to AWS ECR...$(RESET)"
	@aws ecr get-login-password --region ${AWS_REGION} | \
	docker login --username AWS --password-stdin ${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com

ecr-push:
	@echo "$(BLUE)Tagging the Docker image...$(RESET)"
	@docker tag ${APP_NAME}:${DOCKER_TAG} ${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/${ECR_NAMESPACE}/${APP_NAME}:${DOCKER_TAG}
	@echo "$(BLUE)Pushing the Docker image to ECR...$(RESET)"
	@docker push ${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/${ECR_NAMESPACE}/${APP_NAME}:${DOCKER_TAG}

# Should be used within ARM64 environments (e.g., MacOS with M1/M2 chip)
build-and-push-amd64: deps ecr-login
	@echo "$(BLUE)Building and pushing Docker image for AMD64 directly to ECR...$(RESET)"
	@DOCKER_BUILDKIT=1 docker buildx build \
		--platform linux/amd64 \
		--file Dockerfile \
		--tag ${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/${ECR_NAMESPACE}/${APP_NAME}:${DOCKER_TAG} \
		--push .

# This target is for creating a release build for Element Call Client with a specific tag
# Usage: 
#   1. Checkout the tag you want to release: git checkout element-call-client-v1.0.0
#   2. Run: make release
# The tag will be automatically extracted from git
release:
	@CURRENT_TAG=$$(git describe --tags --exact-match 2>/dev/null); \
	if [ -z "$$CURRENT_TAG" ]; then \
		echo "$(RED)Error: You must checkout a git tag before running release.$(RESET)"; \
		echo "$(RED)Usage: git checkout element-call-client-v1.0.0 && make release$(RESET)"; \
		exit 1; \
	fi; \
	echo "$(GREEN)Creating Synapse server release build with tag: $$CURRENT_TAG$(RESET)"; \
	$(MAKE) build-and-push-amd64 DOCKER_TAG=$$CURRENT_TAG; \
	echo "$(GREEN)Synapse server release $$CURRENT_TAG completed successfully.$(RESET)"
