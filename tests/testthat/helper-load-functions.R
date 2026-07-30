repo_file <- function(...) {
  normalizePath(file.path("..", "..", ...), winslash = "/", mustWork = TRUE)
}

source(repo_file("R", "config.R"))
source(repo_file("R", "data_contracts.R"))
source(repo_file("R", "model_gate.R"))
source(repo_file("R", "payout.R"))
source(repo_file("R", "simulate_pricing.R"))
source(repo_file("R", "provisioning.R"))
