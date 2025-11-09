# Terraform-AWS-Wikijs

This demo showcases the use of **AWS Aurora Serverless (RDS)** configured as a **global database cluster** managed entirely through **Terraform**. It serves as the backend for [Wiki.js](https://docs.requarks.io/), an open-source wiki platform.  
The setup first deploys a **primary Aurora cluster** in the region defined by the `primaryRegion` variable in `variables.tf`, followed by **secondary clusters** in each region listed under `secondaryRegions`.  
Additionally, Terraform configures Aurora to authenticate using credentials stored in **AWS Secrets Manager**, which are securely replicated to all participating regions along with their corresponding **regional KMS keys**.  
Each region also hosts its own **ECS cluster** running **Wiki.js containers** as stateless frontends, all connected to the global Aurora database as the single source of truth.

![](images/diagram.png)

## Setup

See `.gitlab-ci.yml` for automated deployment.

1. To initialise Terraform and deploy this to AWS it requires an S3 bucket be created to store state and Lambda artifacts in every region you plan to deploy infrastructure to; with the bucket name being formatted like

   ```
   {AWS_ACCOUNT_ID}-{AWS_REGION}-tfstate-bucket
   E.g. 0123456789-us-east-1-tfstate-bucket
   ```

   Terraform can then be initialted like:

   ```terraform
   terraform init \
     -backend-config="bucket=${BUCKET_NAME}" \
     -backend-config="key=tf-wikijs" \
     -backend-config="region=${BUCKET_REGION}"
   ```

2. Configure the desired variables in `variables.tf`.
   - **primaryRegion** This specifies the primary AWS Region which the writer cluster will be created in. A KMS Key and Secrets Manager Secret will also be created.
   - **secondaryRegions** This is an array of AWS Regions for which a replica reader cluster will be created in. A replica KMS Key and Secrets Manager Secret will also be created.
   - **domain** Route53 domain in the target account. This will cause Route53 Latency records to be created in all specified regions which route to the internet facing application load balancer and then to the ECS tasks running Wiki.js
   - **subDomain** subdomain to prefix the domain with when creating the Route53 records.

3. To see what resources Terraform will deploy you can run `terraform plan` and if that looks ok you can run `terraform apply --auto-approve` which will deploy all resources.

4. The deployed application will initially only launch 1 ECS task in the primary region since Wiki.js needs to go through its initial setup before being able to support additional Wiki.js replicas reading and writing to the same `postgres` RDS Aurora Database
   ![](images/website.png)
   Once the initial setup is complete, you can proceed to launch or terminate ECS tasks running Wiki.js instances in the `primaryRegion` or any specified `secondaryRegions`

## Wiki.js high-availability

Wiki.js supports running with multiple replicas through its `High-Availability` / `HA_ACTIVE` flag, which is only supported when using a `postgres` database.  
When high availability is enabled, Wiki.js instances subscribe to database events, E.g. when a page is updated by another replica, other replicas automatically invalidate that page in their local cache, ensuring it’s re-fetched from the database on the next visit. This keeps all replicas in sync.

## Wiki.js Connecting to an RDS Aurora Database

1. **Ensuring the database exists before ECS startup**  
   Wiki.js expects its target database to exist when ECS tasks first start. However, at that stage, only the RDS cluster and instance have been created — the actual database within the cluster does not yet exist.  
   To automate this, I created the `aws_lambda_function.database_function` resource (only deployed in the primary region). This Lambda runs within the same private network as the Aurora cluster and executes a simple `CREATE DATABASE ${database_name};` command during deployment, ensuring the database is ready when ECS tasks start.

2. **Secure database credential management**  
   Wiki.js supports connecting to the Aurora database using the `DB_USER` and `DB_PASS` environment variables. However, I wanted to avoid hardcoding these credentials in the ECS task definition — both for security and for easier credential rotation in the future.  
   To achieve this, I wrapped the official `requarks/wiki:2.5` image in a custom Docker image that includes an `entrypoint.sh` script. This script retrieves the database username and password from AWS Secrets Manager at runtime before starting the main Wiki.js process.

3. **Enforcing SSL connections**  
   Wiki.js recommends connecting to the configured database over SSL. It supports this via the `DB_SSL_CA` environment variable.  
   The `aws_lambda_function.database_certificate_function` resource dynamically retrieves the correct regional RDS SSL certificate at runtime, ensuring Wiki.js can connect securely to Aurora over SSL.
