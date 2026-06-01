import { env } from "@/env";

const CMS_PUBLIC_URL = env.NEXT_PUBLIC_CMS_URL;

export function resolveMediaUrl(url: string): string {
	return url.startsWith("/") ? `${CMS_PUBLIC_URL}${url}` : url;
}
