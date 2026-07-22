variable "cluster_name" { type = string }
variable "network_name" { type = string }
variable "subnet_cidr" { type = string }

variable "admin_cidrs" {
  description = "SSH/kube-api erisimine izin verilen CIDR listesi"
  type        = list(string)

  # Guardrail: yanlis olani yapmayi ZOR hale getir.
  # Bu validation, plan asamasinda hata verir - apply'a hic gelmez.
  validation {
    condition     = !contains(var.admin_cidrs, "0.0.0.0/0")
    error_message = "admin_cidrs icinde 0.0.0.0/0 kullanilamaz. Kendi IP'ni /32 olarak gir."
  }
}
