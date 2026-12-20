#!/usr/bin/env bash
# CSE363 Azure bonus - tests for Azure Cloud Shell (Bash). Paste the variables first, then any test.

RG=rg-cse363-azure-bonus
VM=vm-cloudnotes
SA=stcloudnoteszes25
CONT=appfiles
APP=cloudnotes-zes25.denmarkeast.cloudapp.azure.com

# ---- Test 1 [Account & resources] Who am I and which subscription?
# Expected: Azure for Students + your AIU account.
az account show --query "{Subscription:name, User:user.name, Tenant:tenantDisplayName}" -o table

# ---- Test 2 [Account & resources] List every resource of the project
# Expected: 10 resources, all in denmarkeast.
az resource list -g $RG --query "[].{Name:name, Type:type, Location:location}" -o table

# ---- Test 3 [Compute & app] VM status, size, IP and DNS name
# Expected: VM running, Standard_B1s, ubuntu 24.04, 9.205.26.179.
az vm show -d -g $RG -n $VM --query "{VM:name, State:powerState, Size:hardwareProfile.vmSize, OS:storageProfile.imageReference.offer, PublicIP:publicIps, FQDN:fqdns}" -o table

# ---- Test 4 [Compute & app] App health over HTTPS
# Expected: JSON with "status":"ok" and HTTP 200.
curl -s -w "\nHTTP %{http_code}\n" https://$APP/health

# ---- Test 5 [Compute & app] HTTP is redirected to HTTPS
# Expected: HTTP 308 -> https://cloudnotes-zes25.../
curl -s -o /dev/null -w "HTTP %{http_code} -> %{redirect_url}\n" http://$APP/

# ---- Test 6 [Compute & app] Show the TLS certificate
# Expected: subject CN = cloudnotes-zes25..., issuer O = Let's Encrypt.
echo | openssl s_client -connect $APP:443 -servername $APP 2>/dev/null | openssl x509 -noout -subject -issuer -dates

# ---- Test 7 [Compute & app] Look inside the VM without SSH (Run Command)
# Expected: the 4 GB data disk (/dev/sdX) mounted on /mnt/appdata, notes.db, containers caddy + cloudnotes Up.
az vm run-command invoke -g $RG -n $VM --command-id RunShellScript --scripts "df -h /mnt/appdata; ls -l /mnt/appdata; docker ps --format '{{.Names}}  {{.Image}}  {{.Status}}  {{.Ports}}'" --query "value[0].message" -o tsv

# ---- Test 8 [Compute & app] (Optional) add a note and read it back
# Expected: POST -> HTTP 302, then the note count goes up by 1.
curl -s -o /dev/null -w "POST -> HTTP %{http_code}\n" -X POST --data-urlencode "text=Hello from Cloud Shell" https://$APP/ ; curl -s https://$APP/health

# ---- Test 9 [Networking & security] Subnets of the VNet
# Expected: snet-public 10.10.1.0/24 (nsg-public), snet-private 10.10.2.0/24 (nsg-private).
az network vnet subnet list -g $RG --vnet-name vnet-cloudnotes --query "[].{Subnet:name, Prefix:addressPrefix, NSG:networkSecurityGroup.id, DefaultOutbound:defaultOutboundAccess}" -o table

# ---- Test 10 [Networking & security] Inbound rules of nsg-public
# Expected: 100 HTTP, 105 HTTPS, 110 SSH-AdminIP, 4000 Deny.
az network nsg rule list -g $RG --nsg-name nsg-public --query "sort_by([], &priority)[].{Priority:priority, Name:name, Port:destinationPortRange, Source:sourceAddressPrefix, Access:access}" -o table

# ---- Test 11 [Networking & security] Inbound rules of nsg-private
# Expected: 100 Allow 5432,6379 from 10.10.1.0/24, 4000 Deny Internet.
az network nsg rule list -g $RG --nsg-name nsg-private --query "sort_by([], &priority)[].{Priority:priority, Name:name, Ports:join(',', destinationPortRanges), Source:sourceAddressPrefix, Access:access}" -o table

# ---- Test 12 [Networking & security] IP flow verify (firewall unit test)
# Expected: 8.8.8.8:22 Deny, 8.8.8.8:443 Allow, admin IP:22 Allow, admin IP:443 Allow.
for SRC in 8.8.8.8 102.41.128.224; do for P in 22 443; do echo "== from $SRC to port $P"; az network watcher test-ip-flow -g $RG --vm $VM --direction Inbound --protocol TCP --local 10.10.1.4:$P --remote $SRC:50000 -o table; done; done

# ---- Test 13 [Networking & security] Live port test from Cloud Shell
# Expected: From Cloud Shell: 22 BLOCKED, 80 OPEN, 443 OPEN, 5000 BLOCKED.
echo "my public IP: $(curl -s https://api.ipify.org)"; for P in 22 80 443 5000; do timeout 6 bash -c "</dev/tcp/$APP/$P" 2>/dev/null && echo "port $P -> OPEN" || echo "port $P -> BLOCKED (timeout)"; done

# ---- Test 14 [Storage] Managed disks and the snapshot
# Expected: osdisk-cloudnotes 30 GB, disk-appdata 4 GB (Attached), snap-appdata-1 incremental.
az disk list -g $RG --query "[].{Disk:name, SizeGB:diskSizeGB, Sku:sku.name, State:diskState}" -o table; az snapshot list -g $RG --query "[].{Snapshot:name, Source:creationData.sourceResourceId, Incremental:incremental}" -o table

# ---- Test 15 [Storage] Storage account security settings
# Expected: Standard_LRS, True, TLS1_2, False, False.
az storage account show -g $RG -n $SA --query "{Sku:sku.name, HttpsOnly:enableHttpsTrafficOnly, MinTLS:minimumTlsVersion, PublicBlobAccess:allowBlobPublicAccess, SharedKeyAccess:allowSharedKeyAccess}" -o table

# ---- Test 16 [Storage] List the blobs (Entra ID login, no keys)
# Expected: docker-compose.yml and hello.txt.
az storage blob list --account-name $SA -c $CONT --auth-mode login --query "[].{Blob:name, Bytes:properties.contentLength, Tier:properties.blobTier}" -o table

# ---- Test 17 [Storage] Download WITHOUT a SAS token
# Expected: PublicAccessNotPermitted, HTTP 409.
curl -s -w "\nHTTP %{http_code}\n" https://$SA.blob.core.windows.net/$CONT/hello.txt

# ---- Test 18 [Storage] Create a read-only SAS and use it (valid and tampered)
# Expected: With SAS: file content + HTTP 200; tampered: HTTP 403.
SAS=$(az storage blob generate-sas --account-name $SA -c $CONT -n hello.txt --permissions r --expiry $(date -u -d "+30 min" +%Y-%m-%dT%H:%MZ) --auth-mode login --as-user --https-only --full-uri -o tsv); echo "SAS: ${SAS%%sig=*}sig=***"; echo "== with SAS:"; curl -s -w "\nHTTP %{http_code}\n" "$SAS"; echo "== tampered sp=r -> sp=rw:"; curl -s -o /dev/null -w "HTTP %{http_code}\n" "${SAS/sp=r&/sp=rw&}"

# ---- Test 19 [Identity (RBAC)] VM managed identity
# Expected: SystemAssigned + principal id.
az vm identity show -g $RG -n $VM --query "{Type:type, PrincipalId:principalId}" -o table

# ---- Test 20 [Identity (RBAC)] Role assignments on the container
# Expected: User: Storage Blob Data Contributor (False); ServicePrincipal: Storage Blob Data Reader (True).
SA_ID=$(az storage account show -g $RG -n $SA --query id -o tsv); az role assignment list --scope $SA_ID/blobServices/default/containers/$CONT --include-inherited --query "[?contains(scope,'$SA')].{Principal:principalName, Type:principalType, Role:roleDefinitionName, ContainerScope:contains(scope,'containers/$CONT')}" -o table

# ---- Test 21 [Identity (RBAC)] What the Reader role is allowed to do
# Expected: .../containers/blobs/read only.
az role definition list --name "Storage Blob Data Reader" --query "[0].{Role:roleName, DataActions:permissions[0].dataActions}" -o json

# ---- Test 22 [Identity (RBAC)] Least-privilege test from inside the VM
# Expected: READ 200, WRITE 403, DELETE 403 (AuthorizationPermissionMismatch).
az vm run-command invoke -g $RG -n $VM --command-id RunShellScript --scripts "bash /home/azureuser/mi-test.sh $SA $CONT" --query "value[0].message" -o tsv

# ---- Test 23 [Cost] Budget of the resource group
# Expected: budget-cse363-bonus, 15, Monthly.
az rest --method get --url "https://management.azure.com/subscriptions/$(az account show --query id -o tsv)/resourceGroups/$RG/providers/Microsoft.Consumption/budgets/budget-cse363-bonus?api-version=2023-05-01" --query "{Name:name, Amount:properties.amount, TimeGrain:properties.timeGrain, CurrentSpend:properties.currentSpend.amount}" -o table

# ---- Test 24 [Account & resources] When was everything created (Activity log)
# Expected: VNet and NSGs at 19:59, VM at 20:01, disk 20:02, storage 20:05, snapshot 20:11.
az monitor activity-log list -g $RG --start-time 2026-12-18T19:55:00Z --end-time 2026-12-18T20:30:00Z --max-events 300 --query "sort_by([?status.value=='Succeeded' && contains(operationName.localizedValue,'reate')].{T:eventTimestamp, O:operationName.localizedValue, R:resourceId}, &T)[].[T,O,R]" -o tsv | grep -v -i deployment | awk -F"\t" '{n=split($3,a,"/"); printf "%s  %-48s %s\n", substr($1,1,19), $2, a[n]}'
