// @vitest-environment jsdom

import { render, screen } from "@testing-library/react";
import { describe, expect, it } from "vitest";
import { Button } from "./button";

describe("Button", () => {
	it("renders the link variant on anchor elements", () => {
		const linkRender = (
			// biome-ignore lint/a11y/useAnchorContent: content is provided by Button children merged onto the render anchor.
			<a href="/contact" />
		);

		render(
			<Button colorScheme="primary" render={linkRender} variant="link">
				Get in touch
			</Button>,
		);

		const link = screen.getByRole("link", { name: /get in touch/i });

		expect(link.getAttribute("href")).toBe("/contact");
		expect(link.className).toContain("h-auto");
		expect(link.className).toContain("p-0");
		expect(link.className).toContain("text-primary");
	});
});
