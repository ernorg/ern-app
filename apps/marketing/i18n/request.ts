import { getRequestConfig } from "next-intl/server";
import { env } from "@/env";
import { defaultLocale, isValidLocale, type Locale } from "@/lib/i18n";
import { assertJsonResponse, geoBypassHeader } from "@/lib/platform";

interface Messages {
	[key: string]: string | Messages;
}

const staleMessagesByLocale = new Map<Locale, Messages>();

function resolveLocale(locale: string | undefined): Locale {
	if (locale) {
		const normalizedLocale = locale.trim().toLowerCase().replaceAll("_", "-");
		if (normalizedLocale === "pt") {
			return "pt-pt";
		}

		if (isValidLocale(normalizedLocale)) {
			return normalizedLocale;
		}
	}

	return defaultLocale;
}

function isMessagesRecord(value: unknown): value is Messages {
	if (!value || typeof value !== "object" || Array.isArray(value)) {
		return false;
	}

	return Object.values(value).every(
		(entry) => typeof entry === "string" || isMessagesRecord(entry),
	);
}

function getMessagesFromPayload(payload: unknown): Messages | null {
	if (!payload || typeof payload !== "object") {
		return null;
	}

	const root = payload as {
		data?: {
			messages?: unknown;
		};
	};

	if (isMessagesRecord(root.data?.messages)) {
		return root.data.messages;
	}

	return null;
}

let cachedLocalFallback: Messages | null = null;

async function loadLocalFallbackMessages(): Promise<Messages> {
	if (cachedLocalFallback) return cachedLocalFallback;
	const raw = (await import("@/messages/en.json")).default as Messages;
	cachedLocalFallback = normalizeMessages(raw);
	return cachedLocalFallback;
}

function isMessageObject(
	value: string | Messages | undefined,
): value is Messages {
	return typeof value === "object" && value !== null && !Array.isArray(value);
}

function setNestedMessage(
	target: Messages,
	path: string[],
	value: string | Messages,
): void {
	const [segment, ...rest] = path;

	if (!segment) {
		return;
	}

	if (rest.length === 0) {
		target[segment] = value;
		return;
	}

	const currentValue = target[segment];
	const nextTarget = isMessageObject(currentValue) ? currentValue : {};

	target[segment] = nextTarget;
	setNestedMessage(nextTarget, rest, value);
}

function normalizeMessages(messages: Messages): Messages {
	const normalized: Messages = {};

	for (const [key, value] of Object.entries(messages)) {
		const normalizedValue = isMessageObject(value)
			? normalizeMessages(value)
			: value;

		if (key.includes(".")) {
			setNestedMessage(normalized, key.split("."), normalizedValue);
			continue;
		}

		normalized[key] = normalizedValue;
	}

	return normalized;
}

function mergeMessages(base: Messages, override: Messages): Messages {
	const merged: Messages = { ...base };

	for (const [key, value] of Object.entries(override)) {
		const existingValue = merged[key];

		if (isMessageObject(existingValue) && isMessageObject(value)) {
			merged[key] = mergeMessages(existingValue, value);
			continue;
		}

		merged[key] = value;
	}

	return merged;
}

async function fetchRemoteMessages(locale: Locale): Promise<Messages> {
	if (!env.PLATFORM_JOBS_SECRET) {
		throw new Error("PLATFORM_JOBS_SECRET is not configured");
	}

	const platformBaseUrl = env.PLATFORM_URL.replace(/\/+$/, "");
	const response = await fetch(
		`${platformBaseUrl}/api/internal/translations?locale=${encodeURIComponent(locale)}`,
		{
			headers: {
				Authorization: `Bearer ${env.PLATFORM_JOBS_SECRET}`,
				...geoBypassHeader(),
			},
			next: {
				tags: [`i18n:${locale}`],
				revalidate: 60,
			},
			signal: AbortSignal.timeout(env.NODE_ENV === "production" ? 2000 : 3000),
		},
	);

	if (!response.ok) {
		throw new Error(
			`Failed to fetch translations for ${locale}: ${response.status}`,
		);
	}

	assertJsonResponse(response, `locale ${locale}`);

	const payload: unknown = await response.json();
	const messages = getMessagesFromPayload(payload);

	if (!messages) {
		throw new Error(`Invalid translations response for locale ${locale}`);
	}

	return messages;
}

export default getRequestConfig(async ({ locale, requestLocale }) => {
	const resolvedLocale = resolveLocale(locale ?? (await requestLocale));
	const localFallbackMessages = await loadLocalFallbackMessages();

	try {
		const remoteMessages = normalizeMessages(
			await fetchRemoteMessages(resolvedLocale),
		);

		if (Object.keys(remoteMessages).length === 0) {
			throw new Error("Remote returned empty messages");
		}

		const messages = mergeMessages(localFallbackMessages, remoteMessages);

		staleMessagesByLocale.set(resolvedLocale, messages);

		return {
			locale: resolvedLocale,
			messages,
		};
	} catch (error) {
		console.warn(
			`[i18n] Remote fetch failed for locale "${resolvedLocale}"`,
			error instanceof Error ? error.message : error,
		);
		const staleMessages = staleMessagesByLocale.get(resolvedLocale);
		if (staleMessages) {
			return {
				locale: resolvedLocale,
				messages: staleMessages,
			};
		}

		return {
			locale: resolvedLocale,
			messages: localFallbackMessages,
		};
	}
});
