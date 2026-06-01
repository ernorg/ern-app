import { createOpenRouter } from "@openrouter/ai-sdk-provider";

export function createOpenRouterClient(appName: string) {
	const apiKey = process.env.OPENROUTER_API_KEY;
	if (!apiKey) {
		throw new Error("OPENROUTER_API_KEY environment variable is required");
	}
	return createOpenRouter({
		apiKey,
		headers: {
			"HTTP-Referer": "https://ern.app/platform",
			"X-Title": appName,
		},
	});
}
