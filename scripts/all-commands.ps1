# CSE363 Azure bonus - every command in execution order (generated from logs/commands.jsonl)
# Run from D:\Azure in PowerShell after 'az login'. Steps marked 'not available' failed for a documented reason.

# [01] step 0.1 - Preparation: Install the Azure CLI on Windows
winget install -e --id Microsoft.AzureCLI --accept-source-agreements --accept-package-agreements --silent --disable-interactivity

# [02] step 0.7 - Preparation: Build and test the Docker image locally first
docker build -t cloudnotes:test ./app ; docker run -d --name cn-test -p 5055:5000 cloudnotes:test ; curl http://127.0.0.1:5055/health

# [03] step 0.2 - Preparation: Sign in to Azure with the university account
az login --use-device-code -o table

# [04] step 0.3 - Preparation: Check the active subscription and my role
az account show --query "{sub:name, user:user.name}" -o json ; az role assignment list --all --assignee <my-object-id> -o table

# [05] step 0.4 - Preparation: Discover the allowed regions (Azure Policy)
az policy assignment list --query "[].{name:displayName, params:parameters}" -o json

# [06] step 0.5 - Preparation: Find a region where cheap B-series VMs are offered
foreach ($l in 'polandcentral','italynorth','spaincentral','austriaeast','denmarkeast') { az vm list-skus -l $l --resource-type virtualMachines --query "[?starts_with(name,'Standard_B') && length(restrictions)==`0`].name" -o tsv }

# [07] step 0.6 - Preparation: Create an SSH key pair for the VM
ssh-keygen -t ed25519 -f ~/.ssh/cloudnotes_azure -N '""' -C cloudnotes-azure -q

# [08] step 1.1 - Setup: Select the subscription
az account set --subscription 'Azure for Students'

# [09] step 1.2 - Setup: Create the resource group
az group create --name rg-cse363-azure-bonus --location denmarkeast --tags project=cse363-azure-bonus owner=student env=demo -o table

# [10] step 1.3 - Networking: Create the VNet with the public subnet
az network vnet create -g rg-cse363-azure-bonus -n vnet-cloudnotes --location denmarkeast --address-prefixes 10.10.0.0/16 --subnet-name snet-public --subnet-prefixes 10.10.1.0/24 --tags project=cse363-azure-bonus owner=student env=demo -o table

# [11] step 1.4 - Networking: Create the NSG for the public subnet
az network nsg create -g rg-cse363-azure-bonus -n nsg-public --location denmarkeast --tags project=cse363-azure-bonus owner=student env=demo -o table

# [12] step 1.5 - Networking: Allow HTTP (80) from the Internet
az network nsg rule create -g rg-cse363-azure-bonus --nsg-name nsg-public -n Allow-HTTP-Internet --priority 100 --direction Inbound --access Allow --protocol Tcp --source-address-prefixes Internet --source-port-ranges '*' --destination-address-prefixes '*' --destination-port-ranges 80 --description 'Public web traffic' -o table

# [13] step 1.6 - Networking: Allow SSH (22) only from the admin IP
az network nsg rule create -g rg-cse363-azure-bonus --nsg-name nsg-public -n Allow-SSH-AdminIP --priority 110 --direction Inbound --access Allow --protocol Tcp --source-address-prefixes 102.41.128.224/32 --source-port-ranges '*' --destination-address-prefixes '*' --destination-port-ranges 22 --description 'Admin SSH from my IP only' -o table

# [14] step 1.7 - Networking: Explicitly deny all other inbound traffic from the Internet
az network nsg rule create -g rg-cse363-azure-bonus --nsg-name nsg-public -n Deny-All-Other-Internet --priority 4000 --direction Inbound --access Deny --protocol '*' --source-address-prefixes Internet --source-port-ranges '*' --destination-address-prefixes '*' --destination-port-ranges '*' --description 'Deny everything else' -o table

# [15] step 1.8 - Networking: Attach the NSG to the public subnet
az network vnet subnet update -g rg-cse363-azure-bonus --vnet-name vnet-cloudnotes -n snet-public --network-security-group nsg-public -o table

# [16] step 1.9 - Networking: Create the NSG for the private subnet
az network nsg create -g rg-cse363-azure-bonus -n nsg-private --location denmarkeast --tags project=cse363-azure-bonus owner=student env=demo --query 'NewNSG.name' -o tsv

# [17] step 1.10 - Networking: Allow only the public subnet to reach the private subnet
az network nsg rule create -g rg-cse363-azure-bonus --nsg-name nsg-private -n Allow-From-Public-Subnet --priority 100 --direction Inbound --access Allow --protocol Tcp --source-address-prefixes 10.10.1.0/24 --source-port-ranges '*' --destination-address-prefixes 10.10.2.0/24 --destination-port-ranges 5432 6379 --description 'Web tier to backend only' -o table

# [18] step 1.11 - Networking: Deny all Internet traffic to the private subnet
az network nsg rule create -g rg-cse363-azure-bonus --nsg-name nsg-private -n Deny-Internet-Inbound --priority 4000 --direction Inbound --access Deny --protocol '*' --source-address-prefixes Internet --source-port-ranges '*' --destination-address-prefixes '*' --destination-port-ranges '*' --description 'Private subnet: no Internet ingress' -o table

# [19] step 1.12 - Networking: Create the private subnet
az network vnet subnet create -g rg-cse363-azure-bonus --vnet-name vnet-cloudnotes -n snet-private --address-prefixes 10.10.2.0/24 --network-security-group nsg-private --default-outbound false --service-endpoints Microsoft.Storage -o table

# [20] step 1.13 - Networking: Verify the VNet and both subnets
az network vnet subnet list -g rg-cse363-azure-bonus --vnet-name vnet-cloudnotes --query '[].{Subnet:name, Prefix:addressPrefix, NSG:networkSecurityGroup.id, DefaultOutbound:defaultOutboundAccess}' -o table

# [21] step 2.1 - Compute: Create a static Standard public IP with a DNS name
az network public-ip create -g rg-cse363-azure-bonus -n pip-cloudnotes --location denmarkeast --sku Standard --allocation-method Static --dns-name cloudnotes-zes25 --tags project=cse363-azure-bonus owner=student env=demo --query 'publicIp.{IP:ipAddress, FQDN:dnsSettings.fqdn}' -o table

# [22] step 2.2 - Compute: Create the Ubuntu Linux VM
az vm create -g rg-cse363-azure-bonus -n vm-cloudnotes --location denmarkeast --image Ubuntu2404 --size Standard_B1s --admin-username azureuser --ssh-key-values D:\Azure\scripts\cloudnotes_azure.pub --authentication-type ssh --vnet-name vnet-cloudnotes --subnet snet-public --public-ip-address pip-cloudnotes --nsg '""' --os-disk-name osdisk-cloudnotes --storage-sku StandardSSD_LRS --os-disk-size-gb 30 --assign-identity '[system]' --tags project=cse363-azure-bonus owner=student env=demo -o table

# [23] step 2.3 - Compute: Try to enable daily auto-shutdown (cost control)
#   NOTE: Not available in Denmark East: auto-shutdown is implemented as a Microsoft.DevTestLab/schedules resource, which is not offered in this region. Cost control was done with a budget (step 5.1) and the cleanup script instead.
# az vm auto-shutdown -g rg-cse363-azure-bonus -n vm-cloudnotes --time 2200 --query '{status:status, time:dailyRecurrence.time, tz:timeZoneId}' -o table

# [24] step 3.1 - Storage: Create a managed data disk
az disk create -g rg-cse363-azure-bonus -n disk-appdata --location denmarkeast --size-gb 4 --sku StandardSSD_LRS --tags project=cse363-azure-bonus owner=student env=demo --query '{Name:name, SizeGB:diskSizeGB, Sku:sku.name, State:diskState}' -o table

# [25] step 3.2 - Storage: Attach the data disk to the VM
az vm disk attach -g rg-cse363-azure-bonus --vm-name vm-cloudnotes --name disk-appdata --lun 0 -o none

# [26] step 3.3 - Storage: Verify the disks of the VM
az vm show -g rg-cse363-azure-bonus -n vm-cloudnotes --query '{OSDisk:storageProfile.osDisk.name, DataDisks:storageProfile.dataDisks[].{Name:name,Lun:lun,SizeGB:diskSizeGB}}' -o json

# [27] step 2.4 - Compute: Test SSH access with the private key
ssh -i ~/.ssh/cloudnotes_azure azureuser@cloudnotes-zes25.denmarkeast.cloudapp.azure.com 'hostnamectl --static; lsb_release -ds; nproc; free -h | head -2'

# [28] step 2.5 - Compute: Copy the setup script and the application to the VM
scp -i ~/.ssh/cloudnotes_azure -r scripts/vm-setup.sh app azureuser@cloudnotes-zes25.denmarkeast.cloudapp.azure.com:~/

# [29] step 3.4 - Storage: Format and mount the data disk, install Docker
ssh -i ~/.ssh/cloudnotes_azure azureuser@cloudnotes-zes25.denmarkeast.cloudapp.azure.com 'sudo bash ~/vm-setup.sh'

# [30] step 4.1 - Identity: Get my own user object id
az ad signed-in-user show --query '{UPN:userPrincipalName, ObjectId:id}' -o table

# [31] step 3.7 - Storage: Register the Microsoft.Storage resource provider
az provider register --namespace Microsoft.Storage --wait

# [32] step 3.7b - Storage: Check the provider registration state
az provider show -n Microsoft.Storage --query registrationState -o tsv

# [33] step 3.8 - Storage: Create the Storage Account
az storage account create -g rg-cse363-azure-bonus -n stcloudnoteszes25 --location denmarkeast --sku Standard_LRS --kind StorageV2 --access-tier Hot --https-only true --min-tls-version TLS1_2 --allow-blob-public-access false --allow-shared-key-access false --tags project=cse363-azure-bonus owner=student env=demo --query '{Name:name, Sku:sku.name, Kind:kind, HttpsOnly:enableHttpsTrafficOnly, MinTLS:minimumTlsVersion, PublicBlob:allowBlobPublicAccess, SharedKey:allowSharedKeyAccess}' -o table

# [34] step 4.2 - Identity: Assign myself Storage Blob Data Contributor on the storage account only
az role assignment create --assignee-object-id e81cb1cb-fe2f-4b09-a592-81b6c9f3c3c9 --assignee-principal-type User --role 'Storage Blob Data Contributor' --scope /subscriptions/6bb65a64-cb31-4406-b2ed-33c337b962a5/resourceGroups/rg-cse363-azure-bonus/providers/Microsoft.Storage/storageAccounts/stcloudnoteszes25 --query '{Role:roleDefinitionName, Scope:scope}' -o json

# [35] step 3.9 - Storage: Create the private blob container
az storage container create --account-name stcloudnoteszes25 -n appfiles --public-access off --auth-mode login -o json

# [36] step 4.3 - Identity: Read the VM's system-assigned managed identity
az vm identity show -g rg-cse363-azure-bonus -n vm-cloudnotes --query '{Type:type, PrincipalId:principalId}' -o table

# [37] step 4.4 - Identity: Grant the VM read-only access to ONE container
az role assignment create --assignee-object-id c1cc61ac-143a-4fb3-b95b-8815f0a0885b --assignee-principal-type ServicePrincipal --role 'Storage Blob Data Reader' --scope '/subscriptions/6bb65a64-cb31-4406-b2ed-33c337b962a5/resourceGroups/rg-cse363-azure-bonus/providers/Microsoft.Storage/storageAccounts/stcloudnoteszes25/blobServices/default/containers/appfiles' -o json

# [38] step 3.10 - Storage: Upload files to the blob container
az storage blob upload-batch --account-name stcloudnoteszes25 -d appfiles -s app/sample-files --auth-mode login --overwrite -o table

# [39] step 3.11 - Storage: List the blobs in the container
az storage blob list --account-name stcloudnoteszes25 -c appfiles --auth-mode login --query '[].{Name:name, Size:properties.contentLength, Tier:properties.blobTier, Modified:properties.lastModified}' -o table

# [40] step 2.6 - Compute: Build and start the container with Docker Compose
ssh -i ~/.ssh/cloudnotes_azure azureuser@cloudnotes-zes25.denmarkeast.cloudapp.azure.com 'cd ~/app && echo STORAGE_ACCOUNT=stcloudnoteszes25 > .env && sudo docker compose up -d --build'

# [41] step 2.7 - Compute: Check the running container
ssh -i ~/.ssh/cloudnotes_azure azureuser@cloudnotes-zes25.denmarkeast.cloudapp.azure.com 'sudo docker ps; sudo docker images cloudnotes'

# [42] step 2.8 - Compute: Test the application from the Internet
curl -s -o NUL -w 'HTTP %{http_code} in %{time_total}s' http://cloudnotes-zes25.denmarkeast.cloudapp.azure.com/

# [43] step 2.8b - Compute: Add sample notes through the web application (3 requests, one shown)
curl -X POST --data-urlencode "text=First note saved on the Azure managed disk" http://cloudnotes-zes25.denmarkeast.cloudapp.azure.com/

# [44] step 2.9 - Compute: Call the /health endpoint
curl -s http://cloudnotes-zes25.denmarkeast.cloudapp.azure.com/health

# [45] step 4.5 - Identity: Test managed identity access from the app (/files)
curl -s http://cloudnotes-zes25.denmarkeast.cloudapp.azure.com/files | Select-String -Pattern 'Authorized|Access failed|hello.txt|docker-compose.yml' | ForEach-Object { $_.Line.Trim() }

# [46] step 1.14 - Networking: Show the effective security rules on the VM's NIC
az network nic list-effective-nsg -g rg-cse363-azure-bonus -n vm-cloudnotesVMNic --query 'value[0].effectiveSecurityRules[?direction==`Inbound`].{Name:name, Priority:priority, Access:access, Ports:join('','',destinationPortRanges), Source:join('','',sourceAddressPrefixes)}' -o table

# [47] step 1.15 - Networking: IP flow verify: SSH from a random Internet address
az network watcher test-ip-flow -g rg-cse363-azure-bonus --vm vm-cloudnotes --direction Inbound --protocol TCP --local 10.10.1.4:22 --remote 8.8.8.8:50000 -o table

# [48] step 1.16 - Networking: IP flow verify: SSH from the admin IP
az network watcher test-ip-flow -g rg-cse363-azure-bonus --vm vm-cloudnotes --direction Inbound --protocol TCP --local 10.10.1.4:22 --remote 102.41.128.224:50000 -o table

# [49] step 1.17 - Networking: IP flow verify: HTTP from the Internet
az network watcher test-ip-flow -g rg-cse363-azure-bonus --vm vm-cloudnotes --direction Inbound --protocol TCP --local 10.10.1.4:80 --remote 8.8.8.8:50000 -o table

# [50] step 1.18 - Networking: Try the container port 5000 directly from the Internet
curl -s -m 8 -o NUL -w 'HTTP %{http_code} (000 = blocked / timed out)' http://cloudnotes-zes25.denmarkeast.cloudapp.azure.com:5000/

# [51] step 3.5 - Storage: Show the application data on the managed disk
ssh -i ~/.ssh/cloudnotes_azure azureuser@cloudnotes-zes25.denmarkeast.cloudapp.azure.com 'df -h /mnt/appdata; ls -l /mnt/appdata; grep appdata /etc/fstab'

# [52] step 3.6 - Storage: Persistence test: restart container and reboot the VM
ssh -i ~/.ssh/cloudnotes_azure azureuser@cloudnotes-zes25.denmarkeast.cloudapp.azure.com 'cd ~/app && sudo docker compose down && sudo docker compose up -d && sudo reboot'  ;  curl http://cloudnotes-zes25.denmarkeast.cloudapp.azure.com/health

# [53] step 3.12 - Storage: Flush writes before the snapshot
ssh -i ~/.ssh/cloudnotes_azure azureuser@cloudnotes-zes25.denmarkeast.cloudapp.azure.com 'sync; sudo docker exec cloudnotes ls -l /data'

# [54] step 3.13 - Storage: Create an incremental snapshot of the data disk
az snapshot create -g rg-cse363-azure-bonus -n snap-appdata-1 --location denmarkeast --source disk-appdata --incremental true --sku Standard_LRS --tags project=cse363-azure-bonus owner=student env=demo --query '{Name:name, SourceDisk:creationData.sourceResourceId, SizeGB:diskSizeGB, Incremental:incremental, State:provisioningState}' -o json

# [55] step 3.14 - Storage: Simulate data loss
ssh -i ~/.ssh/cloudnotes_azure azureuser@cloudnotes-zes25.denmarkeast.cloudapp.azure.com 'cd ~/app && sudo docker compose stop && sudo rm -f /mnt/appdata/notes.db && sudo docker compose start'  ;  curl http://cloudnotes-zes25.denmarkeast.cloudapp.azure.com/health

# [56] step 3.15 - Storage: Create a new managed disk from the snapshot
az disk create -g rg-cse363-azure-bonus -n disk-appdata-restored --location denmarkeast --source snap-appdata-1 --sku StandardSSD_LRS --tags project=cse363-azure-bonus owner=student env=demo --query '{Name:name, SizeGB:diskSizeGB, SourceSnapshot:creationData.sourceResourceId}' -o json

# [57] step 3.16 - Storage: Attach the restored disk to the VM
az vm disk attach -g rg-cse363-azure-bonus --vm-name vm-cloudnotes --name disk-appdata-restored --lun 1 -o none

# [58] step 3.17 - Storage: Mount the restored disk and recover the data
ssh -i ~/.ssh/cloudnotes_azure azureuser@cloudnotes-zes25.denmarkeast.cloudapp.azure.com 'sudo mkdir -p /mnt/restore && sudo mount -o ro,noload $(readlink -f /dev/disk/azure/scsi1/lun1) /mnt/restore && ls -l /mnt/restore && cd ~/app && sudo docker compose stop && sudo cp -p /mnt/restore/notes.db /mnt/appdata/notes.db && sudo docker compose start && sudo umount /mnt/restore'  ;  curl http://cloudnotes-zes25.denmarkeast.cloudapp.azure.com/health

# [59] step 3.18 - Storage: Generate a user-delegation SAS for one blob
az storage blob generate-sas --account-name stcloudnoteszes25 -c appfiles -n hello.txt --permissions r --expiry 2026-12-18T22:15Z --auth-mode login --as-user --https-only --full-uri -o tsv

# [60] step 3.19 - Storage: Download the blob WITH the SAS token
curl -s 'https://stcloudnoteszes25.blob.core.windows.net/appfiles/hello.txt?se=2026-12-18T22%3A15Z&sp=r&spr=https&sv=2026-04-06&sr=b&skoid=e81cb1cb-fe2f-4b09-a592-81b6c9f3c3c9&sktid=37a02594-22f7-411c-9ab1-5bb5e8a6aaed&skt=2026-12-18T20%3A15%3A25Z&ske=2026-12-18T22%3A15%3A00Z&sks=b&skv=2026-04-06&sig=<redacted>'

# [61] step 3.20 - Storage: Try the same blob WITHOUT a SAS token
curl -s -w " [HTTP %{http_code}]" 'https://stcloudnoteszes25.blob.core.windows.net/appfiles/hello.txt'

# [62] step 3.21 - Storage: Tamper with the SAS (change permission r -> rw)
curl -s 'https://stcloudnoteszes25.blob.core.windows.net/appfiles/hello.txt?se=2026-12-18T22%3A15Z&sp=rw&spr=https&sv=2026-04-06&sr=b&skoid=e81cb1cb-fe2f-4b09-a592-81b6c9f3c3c9&sktid=37a02594-22f7-411c-9ab1-5bb5e8a6aaed&skt=2026-12-18T20%3A15%3A25Z&ske=2026-12-18T22%3A15%3A00Z&sks=b&skv=2026-04-06&sig=<redacted>'

# [63] step 3.22 - Storage: Use a SAS after it has expired
curl -s 'https://stcloudnoteszes25.blob.core.windows.net/appfiles/hello.txt?se=2026-12-18T20%3A16Z&sp=r&spr=https&sv=2026-04-06&sr=b&skoid=e81cb1cb-fe2f-4b09-a592-81b6c9f3c3c9&sktid=37a02594-22f7-411c-9ab1-5bb5e8a6aaed&skt=2026-12-18T20%3A15%3A29Z&ske=2026-12-18T20%3A16%3A00Z&sks=b&skv=2026-04-06&sig=<redacted>'

# [64] step 3.23 - Storage: Detach the temporary restored disk
az vm disk detach -g rg-cse363-azure-bonus --vm-name vm-cloudnotes --name disk-appdata-restored -o none

# [65] step 3.24 - Storage: Delete the temporary restored disk
az disk delete -g rg-cse363-azure-bonus -n disk-appdata-restored --yes -o none

# [66] step 4.6 - Identity: List the role assignments created for this project
az role assignment list --scope '/subscriptions/6bb65a64-cb31-4406-b2ed-33c337b962a5/resourceGroups/rg-cse363-azure-bonus/providers/Microsoft.Storage/storageAccounts/stcloudnoteszes25/blobServices/default/containers/appfiles' --include-inherited --query '[?contains(scope,`storageAccounts`)].{Principal:principalName, Type:principalType, Role:roleDefinitionName, Scope:scope}' -o table

# [67] step 4.7 - Identity: Inspect what the Storage Blob Data Reader role allows
az role definition list --name 'Storage Blob Data Reader' --query '[0].{Role:roleName, Actions:permissions[0].actions, DataActions:permissions[0].dataActions}' -o json

# [68] step 4.8 - Identity: Least-privilege test: what can the VM identity do?
scp -i ~/.ssh/cloudnotes_azure scripts/mi-test.sh azureuser@cloudnotes-zes25.denmarkeast.cloudapp.azure.com:~/  ;  ssh -i ~/.ssh/cloudnotes_azure azureuser@cloudnotes-zes25.denmarkeast.cloudapp.azure.com 'bash ~/mi-test.sh stcloudnoteszes25 appfiles'

# [69] step 5.2 - Cost: List everything in the resource group (inventory for cleanup)
az resource list -g rg-cse363-azure-bonus --query '[].{Name:name, Type:type, Location:location}' -o table

# [70] step 5.1 - Cost: Create a monthly 15 USD budget for the resource group
az rest --method put --url 'https://management.azure.com/subscriptions/6bb65a64-cb31-4406-b2ed-33c337b962a5/resourceGroups/rg-cse363-azure-bonus/providers/Microsoft.Consumption/budgets/budget-cse363-bonus?api-version=2023-05-01' --body @scripts/budget.json -o table

# [71] step 1.19 - Networking: Allow HTTPS (443) from the Internet
az network nsg rule create -g rg-cse363-azure-bonus --nsg-name nsg-public -n Allow-HTTPS-Internet --priority 105 --direction Inbound --access Allow --protocol Tcp --source-address-prefixes Internet --source-port-ranges '*' --destination-address-prefixes '*' --destination-port-ranges 443 --description 'Public HTTPS traffic (Caddy + Lets Encrypt)' -o table

# [72] step 2.10 - Compute: Copy the Caddy configuration to the VM
scp -i ~/.ssh/cloudnotes_azure app/Caddyfile app/docker-compose.yml azureuser@cloudnotes-zes25.denmarkeast.cloudapp.azure.com:~/app/

# [73] step 2.11 - Compute: Start Caddy (HTTPS reverse proxy) with Docker Compose
ssh -i ~/.ssh/cloudnotes_azure azureuser@cloudnotes-zes25.denmarkeast.cloudapp.azure.com 'cd ~/app && sudo docker compose up -d && sudo docker ps'

# [74] step 2.12 - Compute: Test HTTPS and the HTTP->HTTPS redirect
curl -s -o NUL -w 'https -> HTTP %{http_code}, TLS verify=%{ssl_verify_result} (0 = valid), %{time_total}s' https://cloudnotes-zes25.denmarkeast.cloudapp.azure.com/ ; curl -s -o NUL -w ' | http -> HTTP %{http_code} redirect to %{redirect_url}' http://cloudnotes-zes25.denmarkeast.cloudapp.azure.com/

# [75] step 2.13 - Compute: Show the TLS certificate
$t=New-Object Net.Sockets.TcpClient('cloudnotes-zes25.denmarkeast.cloudapp.azure.com',443); $s=New-Object Net.Security.SslStream($t.GetStream()); $s.AuthenticateAsClient('cloudnotes-zes25.denmarkeast.cloudapp.azure.com'); $c=New-Object Security.Cryptography.X509Certificates.X509Certificate2($s.RemoteCertificate); 'Subject : '+$c.Subject; 'Issuer  : '+$c.Issuer; 'Valid   : '+$c.NotBefore.ToString('yyyy-MM-dd')+' -> '+$c.NotAfter.ToString('yyyy-MM-dd'); 'Protocol: '+$s.SslProtocol; $t.Close()

# [76] step 2.14 - Compute: Upload the mobile-friendly template
scp -i ~/.ssh/cloudnotes_azure app/templates/base.html azureuser@cloudnotes-zes25.denmarkeast.cloudapp.azure.com:~/app/templates/

# [77] step 2.15 - Compute: Rebuild and restart only the web container
ssh -i ~/.ssh/cloudnotes_azure azureuser@cloudnotes-zes25.denmarkeast.cloudapp.azure.com 'cd ~/app && sudo docker compose up -d --build web && sudo docker ps'
