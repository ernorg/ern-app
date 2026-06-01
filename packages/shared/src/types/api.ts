/**
 * Common API response types
 */

export interface ApiResponse<T> {
	data: T;
	success: boolean;
}

export interface ApiError {
	message: string;
	code?: string;
}

export interface PaginatedResponse<T> {
	data: T[];
	pagination: {
		page: number;
		limit: number;
		total: number;
		totalPages: number;
	};
}
