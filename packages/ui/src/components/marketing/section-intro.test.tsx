// @vitest-environment jsdom

import { render, screen } from "@testing-library/react";
import { describe, expect, it } from "vitest";
import { SectionIntro } from "./section-intro";

describe("SectionIntro", () => {
	it("renders eyebrow, heading, description, and CTA link", () => {
		render(
			<SectionIntro
				cta={{ href: "/contact", label: "Get in touch" }}
				description="Reach out to our team directly via Telegram."
				eyebrow="Support"
				heading={
					<>
						Frequently asked <span>questions</span>
					</>
				}
			/>,
		);

		expect(screen.getByText("Support")).toBeDefined();
		expect(screen.getByText("Frequently asked")).toBeDefined();
		expect(
			screen.getByText("Reach out to our team directly via Telegram."),
		).toBeDefined();

		const link = screen.getByRole("link", { name: /get in touch/i });

		expect(link.getAttribute("href")).toBe("/contact");
	});
});
