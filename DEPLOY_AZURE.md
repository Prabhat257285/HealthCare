# Deploy to Azure App Service (free tier)

This project targets ASP.NET MVC 5 on .NET Framework 4.8. Use **Windows** App Service; Linux App Service does not run classic ASP.NET Framework applications. Microsoft's current ASP.NET Framework quickstart supports the Windows Free (F1) tier.

## Important prerequisites

- An Azure account with an active subscription. Azure may require account verification/payment details even when selecting F1; check the portal's price summary before creating resources.
- A reachable SQL Server database. The development LocalDB connection in `Web.config` is machine-local and cannot be used by Azure App Service. Configure `HealthcareDB` as an Azure SQL or other reachable SQL Server connection string.
- A Cloudflare account, Workers AI API token, and Account ID for the assistant's default Cloudflare provider. Cloudflare documents a 10,000 Neurons/day free allocation; free usage is limited and can stop after the daily allocation is used.

## Configure Gemini for the health assistant

The app is configured to use Gemini with the `gemini-2.5-flash` model. For local development, put `GEMINI_API_KEY=your-key` in the ignored solution-root `.env` file; the app reads it at startup. For Azure or IIS, set `GEMINI_API_KEY` as a server application setting/environment variable and restart the app. Keep the key out of `Web.config`, source control, and browser code. To switch providers, change `HealthChat:Provider` in `HealthCare/Web.config` to `cloudflare` or `openai` and configure that provider's credentials.

## Configure the free Cloudflare AI assistant locally

Create a Workers AI API token in the Cloudflare dashboard and copy your Cloudflare Account ID. Set `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID` as environment variables for IIS Express before starting Visual Studio. In PowerShell, for the current terminal session, run `$env:CLOUDFLARE_API_TOKEN = "your-token"` and `$env:CLOUDFLARE_ACCOUNT_ID = "your-account-id"`, then launch Visual Studio from that same terminal. For hosted IIS/Azure, add both values as application settings and restart the app. Keep credentials out of source control and browser code. To switch back to OpenAI, set `HealthChat:Provider` to `openai` and configure `OPENAI_API_KEY`.

## Create and publish

1. In Visual Studio, open `HealthCare.slnx`, select the `HealthCare` web project, and choose **Publish** > **Azure** > **Azure App Service (Windows)**.
2. Sign in, create a Web App, and select **Free (F1)** for its App Service plan. Confirm the portal or Visual Studio price summary shows F1 before completing creation.
3. Publish the `Release` configuration.
4. In the Web App's **Configuration** settings, add `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID` as application settings. The default model is `@cf/meta/llama-3.1-8b-instruct`. The Cloudflare Workers AI free allocation is limited to 10,000 Neurons each day; see [Cloudflare pricing](https://developers.cloudflare.com/workers-ai/platform/pricing/).
5. Add `HealthcareDB` as a connection string in the Web App configuration. Use SQL authentication or an appropriately configured managed identity; do not use LocalDB or Windows Integrated Security. Apply `Database/HealthcareDB_AllInOne.sql` to that SQL Server first.
6. Browse to `/Account/SetupAdmin` to create the first administrator, then sign in and confirm the app can access its database and assistant.

App Service provides HTTPS on its `azurewebsites.net` hostname. Authentication and session cookies in this project require HTTPS. F1 has resource and usage limits and is intended for development or demonstrations, not production healthcare workloads.

## Publish profile alternative

Visual Studio Publish is recommended for this classic ASP.NET project because it creates the correct Web Deploy package. Keep downloaded publish profiles private; they contain deployment credentials. Never put API keys or database passwords in the repository.
