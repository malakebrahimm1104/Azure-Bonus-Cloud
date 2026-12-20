# Run AFTER the demo video is recorded: removes every billable resource of the bonus.
az group delete --name rg-cse363-azure-bonus --yes --no-wait
# Optional: empty resource group from an earlier attempt
# az group delete --name rg-azure-bonus --yes --no-wait
az group list -o table
