using System;
using System.Configuration;
using System.Linq;
using System.Net.Http;
using System.Text;
using System.Threading.Tasks;
using System.Web.Mvc;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;

namespace HealthCare.Controllers
{
    [Authorize]
    public class HealthChatController : Controller
    {
        [HttpGet]
        public ActionResult Index()
        {
            ViewBag.Title = "Health assistant";
            ViewBag.DisplayName = User.Identity.Name;
            ViewBag.IsDoctor = User.IsInRole("Doctor");
            ViewBag.IsPatient = User.IsInRole("Patient");
            return View();
        }

        [HttpPost, ValidateAntiForgeryToken]
        public async Task<ActionResult> Ask(string question)
        {
            return await GetAiResponse(question, "chat");
        }

        [HttpPost, ValidateAntiForgeryToken]
        public async Task<ActionResult> UseFeature(string feature, string text)
        {
            return await GetAiResponse(text, feature);
        }

        private async Task<ActionResult> GetAiResponse(string question, string feature)
        {
            if (string.IsNullOrWhiteSpace(question))
                return Json(new { ok = false, answer = "Please enter some text." });

            string task;
            switch (feature)
            {
                case "symptoms":
                    task = "Offer cautious symptom guidance: summarize possible broad causes, ask useful follow-up questions, and explain when to seek routine or urgent care. Do not diagnose or recommend medicine or dosage.";
                    break;
                case "lab":
                    task = "Explain the provided lab report wording and values in plain language. Do not diagnose. Mention that reference ranges vary by lab and encourage review with the ordering clinician. Do not infer missing values.";
                    break;
                case "visit":
                    task = "Turn the notes into a concise appointment preparation checklist: key points to tell the clinician, questions to ask, and any details the user may want to bring. Do not diagnose or recommend treatment.";
                    break;
                case "instructions":
                    task = "Rewrite the user's discharge or care instructions in plain language. Preserve all dates, warning signs, and clinician-provided directions exactly. Highlight unclear or missing details as questions for the care team. Never invent or change a treatment instruction.";
                    break;
                case "medlist":
                    task = "Organize the user's medication names and label text into a clear list of what to verify with a pharmacist or clinician. Explain label terms generally. Do not calculate doses, check interactions, or tell the user to start, stop, or change a medicine. For a possible overdose or severe reaction, direct them to emergency services or poison control immediately.";
                    break;
                case "questions":
                    task = "Generate a short prioritized list of neutral questions the user can ask their clinician about the stated concern, tests, options, and follow-up. Do not suggest a diagnosis or treatment.";
                    break;
                case "timeline":
                    task = "Create a concise, neutral symptom timeline for the user to share with a clinician. Extract only details the user provided: when it started, how it changed, frequency, context or triggers, impact on daily life, and associated symptoms. Use 'not provided' for missing details and end with a short list of useful details the user could add. Do not diagnose, assess severity, or recommend treatment.";
                    break;
                case "wellness":
                    task = "Help the user create a brief weekly wellness reflection from the observations they provide about sleep, movement, hydration, stress, mood, and energy. Summarize patterns neutrally, identify one or two questions they may wish to discuss with a clinician, and suggest only small, general, optional wellbeing habits. Do not diagnose, set targets, or imply that this replaces professional care. Respect any limitations the user mentions.";
                    break;
                default:
                    task = "Answer the user's general health information question cautiously and clearly.";
                    break;
            }

            var provider = ConfigurationManager.AppSettings["HealthChat:Provider"] ?? "cloudflare";
            var cloudflare = string.Equals(provider, "cloudflare", StringComparison.OrdinalIgnoreCase);
            var gemini = string.Equals(provider, "gemini", StringComparison.OrdinalIgnoreCase);
            var apiKey = cloudflare
                ? Environment.GetEnvironmentVariable("CLOUDFLARE_API_TOKEN")
                : gemini
                    ? Environment.GetEnvironmentVariable("GEMINI_API_KEY")
                    : Environment.GetEnvironmentVariable("OPENAI_API_KEY");
            if (string.IsNullOrWhiteSpace(apiKey))
                apiKey = ConfigurationManager.AppSettings[cloudflare ? "Cloudflare:ApiToken" : gemini ? "Gemini:ApiKey" : "OpenAI:ApiKey"];
            var model = ConfigurationManager.AppSettings["HealthChat:Model"];
            var endpoint = "https://api.openai.com/v1/responses";
            if (cloudflare)
            {
                var accountId = Environment.GetEnvironmentVariable("CLOUDFLARE_ACCOUNT_ID");
                if (string.IsNullOrWhiteSpace(accountId)) accountId = ConfigurationManager.AppSettings["Cloudflare:AccountId"];
                if (string.IsNullOrWhiteSpace(accountId))
                    return Json(new { ok = false, code = "not_configured", answer = "Cloudflare Workers AI needs an account ID. Set CLOUDFLARE_ACCOUNT_ID in the server configuration." });
                endpoint = "https://api.cloudflare.com/client/v4/accounts/" + Uri.EscapeDataString(accountId) + "/ai/v1/chat/completions";
                if (string.IsNullOrWhiteSpace(model)) model = "@cf/meta/llama-3.1-8b-instruct";
            }
            else if (gemini)
            {
                if (string.IsNullOrWhiteSpace(model)) model = "gemini-2.5-flash";
                endpoint = "https://generativelanguage.googleapis.com/v1beta/models/" + Uri.EscapeDataString(model) + ":generateContent";
            }
            else if (string.IsNullOrWhiteSpace(model))
                model = "gpt-4o-mini";
            if (string.IsNullOrWhiteSpace(apiKey))
                return Json(new { ok = false, code = "not_configured", answer = cloudflare
                    ? "Cloudflare Workers AI needs an API token. Set CLOUDFLARE_API_TOKEN in the server configuration."
                    : gemini
                        ? "The AI assistant needs a Gemini API key. Set GEMINI_API_KEY in the server configuration."
                        : "The AI assistant needs an OpenAI API key. Set OPENAI_API_KEY in the server configuration." });

            try
            {
                using (var client = new HttpClient())
                {
                    client.Timeout = TimeSpan.FromSeconds(45);
                    if (gemini)
                        client.DefaultRequestHeaders.Add("x-goog-api-key", apiKey);
                    else
                        client.DefaultRequestHeaders.Authorization = new System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", apiKey);
                    var instructions = "You are CareFlow's health information assistant. " + task + " You are not a doctor and cannot diagnose or prescribe. Encourage consultation with a licensed clinician, especially for persistent or worsening symptoms. Never recommend starting, stopping, or changing prescription medicine or provide personalized dosage. If symptoms suggest an emergency (such as severe trouble breathing, chest pain, stroke signs, severe bleeding, or loss of consciousness), tell the user to contact local emergency services immediately. Ask the user not to share identifying or sensitive personal information. Keep answers concise and explain uncertainty.";
                    object payload = gemini ? (object)new
                    {
                        systemInstruction = new { parts = new[] { new { text = instructions } } },
                        contents = new[] { new { role = "user", parts = new[] { new { text = question } } } },
                        generationConfig = new { maxOutputTokens = 500 }
                    } : cloudflare ? (object)new
                    {
                        model = model,
                        messages = new[] { new { role = "system", content = instructions }, new { role = "user", content = question } },
                        max_tokens = 500
                    } : new
                    {
                        model = model,
                        instructions = instructions,
                        input = question,
                        max_output_tokens = 500
                    };
                    var response = await client.PostAsync(endpoint, new StringContent(JsonConvert.SerializeObject(payload), Encoding.UTF8, "application/json"));
                    var body = await response.Content.ReadAsStringAsync();
                    if (!response.IsSuccessStatusCode)
                    {
                        JObject error;
                        try { error = JObject.Parse(body); }
                        catch (JsonException) { error = new JObject(); }
                        var providerMessage = (string)error["error"]?["message"] ?? string.Empty;
                        var providerCode = (string)error["error"]?["code"] ?? string.Empty;
                        var providerType = (string)error["error"]?["type"] ?? string.Empty;
                        var errorDetails = string.Join(" ", providerCode, providerType, providerMessage);
                        var statusCode = (int)response.StatusCode;
                        var errorAnswer = string.Empty;
                        if (statusCode == 400 && gemini && errorDetails.IndexOf("API_KEY_INVALID", StringComparison.OrdinalIgnoreCase) >= 0)
                            errorAnswer = "The Gemini API key is invalid. Update GEMINI_API_KEY in the server configuration.";
                        else if (statusCode == 401 || statusCode == 403)
                            errorAnswer = gemini
                                ? "The Gemini API key is invalid. Update GEMINI_API_KEY in the server configuration."
                                : cloudflare
                                    ? "The Cloudflare API token is invalid. Update CLOUDFLARE_API_TOKEN in the server configuration."
                                    : "The AI assistant API key is invalid. Update OPENAI_API_KEY in the server configuration.";
                        else if (statusCode == 429 && (errorDetails.IndexOf("quota", StringComparison.OrdinalIgnoreCase) >= 0 || errorDetails.IndexOf("billing", StringComparison.OrdinalIgnoreCase) >= 0 || errorDetails.IndexOf("credit", StringComparison.OrdinalIgnoreCase) >= 0 || string.Equals(providerCode, "insufficient_quota", StringComparison.OrdinalIgnoreCase)))
                            errorAnswer = gemini
                                ? "The Gemini API quota or billing limit has been reached. Check the Google AI project quota and billing settings."
                                : cloudflare
                                    ? "The Cloudflare Workers AI quota has been reached. Check the account's Workers AI limits."
                                    : "The OpenAI API account has no available quota or credits. Check API billing and the spending limit. ChatGPT subscriptions do not include API usage.";
                        else if (statusCode == 429)
                            errorAnswer = gemini
                                ? "The Gemini API rate limit was reached. Wait briefly before trying again."
                                : cloudflare
                                    ? "The Cloudflare Workers AI rate limit was reached. Wait briefly before trying again."
                                    : "The OpenAI API rate limit was reached. Wait briefly before trying again.";
                        else if (gemini && errorDetails.IndexOf("API_KEY_INVALID", StringComparison.OrdinalIgnoreCase) >= 0)
                            errorAnswer = "The Gemini API key is invalid. Update GEMINI_API_KEY in the server configuration.";
                        else if (gemini && (errorDetails.IndexOf("model", StringComparison.OrdinalIgnoreCase) >= 0 || errorDetails.IndexOf("not found", StringComparison.OrdinalIgnoreCase) >= 0))
                            errorAnswer = "The configured Gemini model is unavailable. Check HealthChat:Model in the server configuration.";
                        else if (statusCode >= 500)
                            errorAnswer = "The AI provider is temporarily unavailable. Please try again shortly.";
                        else if (!string.IsNullOrWhiteSpace(providerMessage))
                            errorAnswer = "The AI provider rejected the request: " + providerMessage;
                        else
                            errorAnswer = "The AI service could not complete this request (HTTP " + statusCode + "). Check the server log for provider details.";
                        System.Diagnostics.Trace.TraceWarning("Health assistant provider error provider={0}, status={1}, code={2}, type={3}, message={4}", provider, statusCode, providerCode, providerType, providerMessage);
                        return Json(new { ok = false, code = "provider_error", answer = errorAnswer });
                    }

                    var result = JObject.Parse(body);
                    if (gemini)
                    {
                        var geminiAnswer = string.Join("\n", result["candidates"] is JArray candidates
                            ? candidates.SelectMany(candidate => candidate["content"]?["parts"] is JArray parts ? parts : new JArray())
                                .Select(part => (string)part["text"])
                                .Where(text => !string.IsNullOrWhiteSpace(text))
                            : Enumerable.Empty<string>());
                        if (string.IsNullOrWhiteSpace(geminiAnswer))
                            return Json(new { ok = false, code = "empty_response", answer = "The AI service returned an empty answer. Please try again." });
                        return Json(new { ok = true, answer = geminiAnswer });
                    }
                    if (cloudflare)
                    {
                        var chatAnswer = (string)result["choices"]?[0]?["message"]?["content"];
                        if (string.IsNullOrWhiteSpace(chatAnswer))
                            chatAnswer = (string)result["result"]?["response"];
                        if (string.IsNullOrWhiteSpace(chatAnswer))
                            return Json(new { ok = false, code = "empty_response", answer = "The AI service returned an empty answer. Please try again." });
                        return Json(new { ok = true, answer = chatAnswer });
                    }
                    // Responses can contain multiple output items and content blocks. Collect
                    // all text blocks instead of assuming the first item is the answer.
                    var answer = string.Join("\n", result["output"] is JArray output
                        ? output.SelectMany(item => item["content"] is JArray content ? content : new JArray())
                            .Where(block => string.Equals((string)block["type"], "output_text", StringComparison.Ordinal))
                            .Select(block => (string)block["text"])
                            .Where(text => !string.IsNullOrWhiteSpace(text))
                        : Enumerable.Empty<string>());
                    if (string.IsNullOrWhiteSpace(answer) && result["output_text"] != null)
                        answer = (string)result["output_text"];
                    if (string.IsNullOrWhiteSpace(answer))
                        answer = "I couldn't form a safe answer to that. Please ask a healthcare professional.";
                    return Json(new { ok = true, answer = answer });
                }
            }
            catch (TaskCanceledException)
            {
                return Json(new { ok = false, code = "timeout", answer = "The AI request took too long. Check the server's internet connection and try again." });
            }
            catch (Exception ex)
            {
                System.Diagnostics.Trace.TraceError("Health assistant request failed: {0}", ex.Message);
                return Json(new { ok = false, code = "unavailable", answer = "The AI assistant could not reach the service. Check the server's internet connection and try again." });
            }
        }
    }
}
