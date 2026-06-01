import type { ApiError, ApiResponse } from "../types/api";

/**
 * Type-safe fetch wrapper
 */
export async function apiClient<T>(
	url: string,
	options?: RequestInit,
): Promise<ApiResponse<T>> {
	const response = await fetch(url, {
		...options,
		headers: {
			"Content-Type": "application/json",
			...options?.headers,
		},
	});

	if (!response.ok) {
		const error = (await response.json().catch(() => ({
			message: response.statusText,
			code: String(response.status),
		}))) as ApiError;
		throw error;
	}

	const data = (await response.json()) as T;
	return { data, success: true };
}
