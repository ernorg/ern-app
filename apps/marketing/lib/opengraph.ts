import {
	createSerializer,
	type inferParserType,
	parseAsString,
} from "nuqs/server";

export const openGraphSearchParams = {
	title: parseAsString,
	description: parseAsString,
};

export type OpenGraphParams = Partial<
	inferParserType<typeof openGraphSearchParams>
>;

/**
 * Get the URL for the OpenGraph image.
 * @param params - The parameters for the OpenGraph image.
 * @returns The URL for the OpenGraph image.
 */
export const getOpenGraphImageUrl = (
	params: Record<string, string | null | undefined>,
) => {
	const serialize = createSerializer(openGraphSearchParams);
	const searchParams = serialize(params);

	return `/og${searchParams}`;
};
