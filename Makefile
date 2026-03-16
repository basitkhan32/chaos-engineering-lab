KUBECTL      := kubectl
NS           ?= default
LABEL        ?= app=nginx
DURATION     ?= 60s
PROMETHEUS   ?= http://localhost:9090

.DEFAULT_GOAL := help

.PHONY: help preflight install-litmus install-chaos-mesh \
        litmus-pod-kill litmus-network-chaos litmus-cpu-stress litmus-pod-memory-hog \
        chaos-mesh-pod-kill chaos-mesh-network-delay chaos-mesh-network-loss \
        chaos-mesh-cpu-stress chaos-mesh-io-chaos \
        abort-litmus abort-chaos-mesh snapshot report clean

help:
	@echo ""
	@echo "  chaos-engineering-lab"
	@echo ""
	@echo "  Setup:"
	@echo "    make install-litmus          Install LitmusChaos operator"
	@echo "    make install-chaos-mesh      Install Chaos Mesh via Helm"
	@echo ""
	@echo "  Safety:"
	@echo "    make preflight               Check SLO health before any experiment"
	@echo "    make abort-litmus            Emergency stop all Litmus engines"
	@echo "    make abort-chaos-mesh        Emergency stop all Chaos Mesh experiments"
	@echo ""
	@echo "  Litmus experiments (NS=<ns> LABEL=<k=v> DURATION=<sec>):"
	@echo "    make litmus-pod-kill"
	@echo "    make litmus-network-chaos"
	@echo "    make litmus-cpu-stress"
	@echo "    make litmus-pod-memory-hog"
	@echo ""
	@echo "  Chaos Mesh experiments (NS=<ns> LABEL=<k=v> DURATION=<dur>):"
	@echo "    make chaos-mesh-pod-kill"
	@echo "    make chaos-mesh-network-delay"
	@echo "    make chaos-mesh-network-loss"
	@echo "    make chaos-mesh-cpu-stress"
	@echo "    make chaos-mesh-io-chaos"
	@echo ""
	@echo "  Reporting:"
	@echo "    make snapshot                Capture SLO metrics snapshot"
	@echo "    make report                  Generate full SLO impact report"
	@echo ""

# ---------------------------------------------------------------------------
# Setup
# ---------------------------------------------------------------------------

install-litmus:
	$(KUBECTL) apply -f https://litmuschaos.github.io/litmus/litmus-operator-v3.0.0.yaml
	@echo "Waiting for Litmus operator to be ready..."
	$(KUBECTL) wait --for=condition=available --timeout=120s \
		deployment/chaos-operator-ce -n litmus

install-chaos-mesh:
	helm repo add chaos-mesh https://charts.chaos-mesh.org
	helm repo update
	helm upgrade --install chaos-mesh chaos-mesh/chaos-mesh \
		--namespace chaos-testing --create-namespace \
		--set chaosDaemon.runtime=containerd \
		--set chaosDaemon.socketPath=/run/containerd/containerd.sock
	@echo "Chaos Mesh installed in namespace chaos-testing"

# ---------------------------------------------------------------------------
# Safety
# ---------------------------------------------------------------------------

preflight:
	@PROMETHEUS=$(PROMETHEUS) bash scripts/preflight.sh

abort-litmus:
	@echo "EMERGENCY ABORT: Annotating all ChaosEngines to stop..."
	$(KUBECTL) get chaosengine -A -o json | \
		jq -r '.items[] | .metadata.namespace + " " + .metadata.name' | \
		xargs -I{} sh -c 'ns=$$(echo {} | cut -d" " -f1); name=$$(echo {} | cut -d" " -f2); \
		$(KUBECTL) annotate chaosengine $$name -n $$ns litmuschaos.io/abort="true" --overwrite'

abort-chaos-mesh:
	@echo "EMERGENCY ABORT: Deleting all Chaos Mesh experiments..."
	$(KUBECTL) delete podchaos,networkchaos,stresschaos,iochaos --all -A 2>/dev/null || true

# ---------------------------------------------------------------------------
# Litmus experiments
# ---------------------------------------------------------------------------

litmus-pod-kill:
	@$(MAKE) preflight
	$(KUBECTL) apply -f experiments/litmus/pod-kill/rbac.yaml
	$(KUBECTL) apply -f experiments/litmus/pod-kill/experiment.yaml
	NS=$(NS) LABEL=$(LABEL) DURATION=$(DURATION) \
		envsubst < experiments/litmus/pod-kill/engine.yaml | $(KUBECTL) apply -f -

litmus-network-chaos:
	@$(MAKE) preflight
	$(KUBECTL) apply -f experiments/litmus/network-chaos/rbac.yaml
	$(KUBECTL) apply -f experiments/litmus/network-chaos/experiment.yaml
	NS=$(NS) LABEL=$(LABEL) DURATION=$(DURATION) \
		envsubst < experiments/litmus/network-chaos/engine.yaml | $(KUBECTL) apply -f -

litmus-cpu-stress:
	@$(MAKE) preflight
	$(KUBECTL) apply -f experiments/litmus/cpu-stress/rbac.yaml
	$(KUBECTL) apply -f experiments/litmus/cpu-stress/experiment.yaml
	NS=$(NS) LABEL=$(LABEL) DURATION=$(DURATION) \
		envsubst < experiments/litmus/cpu-stress/engine.yaml | $(KUBECTL) apply -f -

litmus-pod-memory-hog:
	@$(MAKE) preflight
	$(KUBECTL) apply -f experiments/litmus/pod-memory-hog/rbac.yaml
	$(KUBECTL) apply -f experiments/litmus/pod-memory-hog/experiment.yaml
	NS=$(NS) LABEL=$(LABEL) DURATION=$(DURATION) \
		envsubst < experiments/litmus/pod-memory-hog/engine.yaml | $(KUBECTL) apply -f -

# ---------------------------------------------------------------------------
# Chaos Mesh experiments
# ---------------------------------------------------------------------------

chaos-mesh-pod-kill:
	@$(MAKE) preflight
	NS=$(NS) LABEL=$(LABEL) DURATION=$(DURATION) \
		envsubst < experiments/chaos-mesh/pod-kill.yaml | $(KUBECTL) apply -f -

chaos-mesh-network-delay:
	@$(MAKE) preflight
	NS=$(NS) LABEL=$(LABEL) DURATION=$(DURATION) \
		envsubst < experiments/chaos-mesh/network-delay.yaml | $(KUBECTL) apply -f -

chaos-mesh-network-loss:
	@$(MAKE) preflight
	NS=$(NS) LABEL=$(LABEL) DURATION=$(DURATION) \
		envsubst < experiments/chaos-mesh/network-loss.yaml | $(KUBECTL) apply -f -

chaos-mesh-cpu-stress:
	@$(MAKE) preflight
	NS=$(NS) LABEL=$(LABEL) DURATION=$(DURATION) \
		envsubst < experiments/chaos-mesh/cpu-stress.yaml | $(KUBECTL) apply -f -

chaos-mesh-io-chaos:
	@$(MAKE) preflight
	NS=$(NS) LABEL=$(LABEL) DURATION=$(DURATION) \
		envsubst < experiments/chaos-mesh/io-chaos.yaml | $(KUBECTL) apply -f -

# ---------------------------------------------------------------------------
# Reporting
# ---------------------------------------------------------------------------

snapshot:
	@PROMETHEUS=$(PROMETHEUS) bash scripts/slo-snapshot.sh

report:
	@PROMETHEUS=$(PROMETHEUS) bash scripts/generate-report.sh

clean:
	rm -f reports/output/*.md reports/output/*.json
