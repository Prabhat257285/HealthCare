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
            if (string.IsNullOrWhiteSpace(question) || question.Length > 4000)
                return Json(new { ok = false, answer = "Please enter text of up to 4,000 characters." });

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
                default:
                    task = "Answer the user's general health information question cautiously and clearly.";
                    break;
            }

            var apiKey = Environment.GetEnvironmentVariable("OPENAI_API_KEY");
            if (string.IsNullOrWhiteSpace(apiKey))
                return Json(new { ok = false, answer = "The health assistant is not configured yet. Set the OPENAI_API_KEY environment variable on the server and restart the application." });

            try
            {
                using (var client = new HttpClient())
                {
                    client.Timeout = TimeSpan.FromSeconds(45);
                    client.DefaultRequestHeaders.Authorization = new System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", apiKey);
                    var payload = new
                    {
                        model = ConfigurationManager.AppSettings["HealthChat:Model"] ?? "gpt-4o-mini",
                        instructions = "You are CareFlow's health information assistant. " + task + " You are not a doctor and cannot diagnose or prescribe. Encourage consultation with a licensed clinician, especially for persistent or worsening symptoms. Never recommend starting, stopping, or changing prescription medicine or provide personalized dosage. If symptoms suggest an emergency (such as severe trouble breathing, chest pain, stroke signs, severe bleeding, or loss of consciousness), tell the user to contact local emergency services immediately. Ask the user not to share identifying or sensitive personal information. Keep answers concise and explain uncertainty.",
                        input = question,
                        max_output_tokens = 500
                    };
                    var response = await client.PostAsync("https://api.openai.com/v1/responses", new StringContent(JsonConvert.SerializeObject(payload), Encoding.UTF8, "application/json"));
                    var body = await response.Content.ReadAsStringAsync();
                    if (!response.IsSuccessStatusCode)
                    {
                        System.Diagnostics.Trace.TraceWarning("Health assistant provider returned HTTP {0}.", (int)response.StatusCode);
                        return Json(new { ok = false, answer = "I couldn't get an answer right now. Please try again shortly." });
                    }

                    var result = JObject.Parse(body);
                    // Responses can contain multiple output items and content blocks. Collect
                    // all text blocks instead of assuming the first item is the answer.
                    var answer = string.Join("\n", result["output"] is JArray output
                        ? output.SelectMany(item => item["content"] is JArray content ? content : new JArray())
                            .Where(block => string.Equals((string)block["type"], "output_text", StringComparison.Ordinal))
                            .Select(block => (string)block["text"])
                            .Where(text => !string.IsNullOrWhiteSpace(text))
                        : Enumerable.Empty<string>());
                    if (string.IsNullOrWhiteSpace(answer))
                        answer = "I couldn't form a safe answer to that. Please ask a healthcare professional.";
                    return Json(new { ok = true, answer = answer });
                }
            }
            catch (TaskCanceledException)
            {
                return Json(new { ok = false, answer = "The request took too long. Please try again." });
            }
            catch (Exception ex)
            {
                System.Diagnostics.Trace.TraceError("Health assistant request failed: {0}", ex.Message);
                return Json(new { ok = false, answer = "The health assistant is temporarily unavailable. Please try again later." });
            }
        }
    }
}
