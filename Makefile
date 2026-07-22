# Ekip ortaminda "hangi komutu nasil calistiriyorduk" sorusu olmamali.
# Tek giris noktasi: make.

ENV ?= dev
TFDIR = environments/$(ENV)

.PHONY: help
help:
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2}'

## --- Terraform ---
.PHONY: init
init: ## Backend'i baglayarak init (ENV=dev|prod)
	cd $(TFDIR) && terraform init -backend-config=backend.hcl -reconfigure

.PHONY: fmt
fmt: ## Kod formatla
	terraform fmt -recursive

.PHONY: validate
validate: ## Syntax + tip kontrolu
	cd $(TFDIR) && terraform validate

.PHONY: plan
plan: ## Plan (herkes calistirabilir)
	cd $(TFDIR) && terraform plan -out=tfplan

.PHONY: apply
apply: ## Apply (prod'da bunu CI yapmali, sen degil)
	cd $(TFDIR) && terraform apply tfplan

.PHONY: destroy
destroy: ## Ortami yok et
	cd $(TFDIR) && terraform destroy

## --- Sirlar ---
.PHONY: seed-token
seed-token: ## RKE2 token'ini uret ve Secret Manager'a yaz (tek seferlik)
	@SECRET=$$(cd $(TFDIR) && terraform output -raw token_secret_id) ; \
	PROJECT=$$(cd $(TFDIR) && terraform output -json ansible_vars | jq -r .project_id) ; \
	if gcloud secrets versions list $$SECRET --project=$$PROJECT --limit=1 --format='value(name)' | grep -q . ; then \
	  echo ">>> Token zaten var, atlaniyor. Rotasyon icin: make rotate-token" ; \
	else \
	  openssl rand -hex 32 | tr -d '\n' | gcloud secrets versions add $$SECRET --project=$$PROJECT --data-file=- ; \
	  echo ">>> Token olusturuldu. Degeri hicbir yerde loglanmadi." ; \
	fi

.PHONY: rotate-token
rotate-token: ## Token'i yenile (Senaryo 9)
	@SECRET=$$(cd $(TFDIR) && terraform output -raw token_secret_id) ; \
	PROJECT=$$(cd $(TFDIR) && terraform output -json ansible_vars | jq -r .project_id) ; \
	openssl rand -hex 32 | tr -d '\n' | gcloud secrets versions add $$SECRET --project=$$PROJECT --data-file=- ; \
	echo ">>> Yeni surum eklendi. MEVCUT node'lar etkilenmez, YENI node'lar yeni token'i alir."

## --- Ansible ---
.PHONY: ansible-vars
ansible-vars: ## Terraform ciktisini Ansible degiskenlerine cevir
	@cd $(TFDIR) && terraform output -json ansible_vars \
	  | jq -r 'to_entries | map("\(.key): \"\(.value)\"") | .[]' \
	  > ../../ansible/group_vars/all/terraform.yml
	@echo "---" | cat - ansible/group_vars/all/terraform.yml > /tmp/tfvars && mv /tmp/tfvars ansible/group_vars/all/terraform.yml
	@echo ">>> ansible/group_vars/all/terraform.yml guncellendi (git'e girmez)"

.PHONY: inventory
inventory: ## Dinamik envanteri goster
	@cd ansible && ansible-inventory -i inventory/$(ENV).gcp.yml --graph

.PHONY: playbook
playbook: ansible-vars ## Cluster'i kur
	@cd ansible && ansible-playbook -i inventory/$(ENV).gcp.yml site.yml

.PHONY: lint
lint: ## Tum lint kontrolleri (CI'da da bunlar kosar)
	terraform fmt -check -recursive
	cd ansible && ansible-lint site.yml roles/

## --- Isletme ---
.PHONY: drift
drift: ## Kod ile gercek durum arasinda fark var mi? (Senaryo 4)
	cd $(TFDIR) && terraform plan -detailed-exitcode -lock=false ; \
	  case $$? in 0) echo ">>> Drift YOK" ;; 2) echo ">>> DRIFT VAR - yukaridaki plan'i incele" ;; esac

.PHONY: kubeconfig
kubeconfig: ## Kubeconfig yolunu goster
	@echo "export KUBECONFIG=$$PWD/ansible/kubeconfig-$(ENV).yaml"

.PHONY: cost
cost: ## Kabaca aylik maliyet
	@cd $(TFDIR) && echo "master: $$(grep master_count terraform.tfvars | grep -o '[0-9]*') x $$(grep master_machine_type terraform.tfvars | cut -d'"' -f2)" && \
	 echo "worker: $$(grep worker_count terraform.tfvars | grep -o '[0-9]*') x $$(grep worker_machine_type terraform.tfvars | cut -d'"' -f2)" && \
	 echo "+ LB + NAT + disk. Kesin rakam icin: infracost breakdown --path ."

.PHONY: deps
deps: ## Ansible bagimliliklari (bir kez)
	pipx inject ansible google-auth requests google-auth-httplib2
	cd ansible && ansible-galaxy collection install -r requirements.yml
