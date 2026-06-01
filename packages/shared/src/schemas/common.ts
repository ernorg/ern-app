import { z } from "zod";

/**
 * Common Zod schemas for validation across apps
 */

export const paginationSchema = z.object({
	page: z.coerce.number().int().positive().default(1),
	limit: z.coerce.number().int().positive().max(100).default(20),
});

export type Pagination = z.infer<typeof paginationSchema>;

export const idSchema = z.string().uuid();

export const addressSchema = z.string().regex(/^0x[a-fA-F0-9]{40}$/, {
	message: "Invalid Ethereum address",
});

export type Address = z.infer<typeof addressSchema>;
