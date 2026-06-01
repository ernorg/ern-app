// @vitest-environment jsdom

import { render, screen } from "@testing-library/react";
import { describe, expect, it } from "vitest";
import { TrustProofSection } from "./trust-proof-section";

describe("TrustProofSection", () => {
	it("renders the intro and all proof items", () => {
		render(
			<TrustProofSection
				description="Every claim on this page is backed by on-chain data, public audit reports, or open-source code."
				eyebrow="Trust & Security"
				heading="Verifiable. Not promised."
				items={[
					{
						ctaLabel: "View audit report",
						description:
							"Full audit report publicly available. All critical and medium findings resolved before mainnet deployment.",
						href: "/audit",
						eyebrow: "Audited",
						title: "Smart Contract Audit by Creed",
					},
					{
						ctaLabel: "View contracts",
						description:
							"Your deposits remain in your control. The protocol has no ability to access, freeze, or redirect user funds at any point.",
						href: "/contracts",
						eyebrow: "Non-Custodial",
						title: "No Admin Keys to User Funds",
					},
					{
						ctaLabel: "Read documentation",
						description:
							"Withdraw your principal and earned Bitcoin at any time. No exit windows, no waiting periods, no penalties.",
						href: "/docs",
						eyebrow: "Withdraw Anytime",
						title: "No Lockups. No Queues.",
					},
				]}
			/>,
		);

		expect(screen.getByText("Trust & Security")).toBeDefined();
		expect(screen.getByText("Verifiable. Not promised.")).toBeDefined();
		expect(
			screen.getByText(
				"Every claim on this page is backed by on-chain data, public audit reports, or open-source code.",
			),
		).toBeDefined();

		expect(screen.getByText("Audited")).toBeDefined();
		expect(screen.getByText("Smart Contract Audit by Creed")).toBeDefined();
		expect(
			screen
				.getByRole("link", { name: /view audit report/i })
				.getAttribute("href"),
		).toBe("/audit");
		expect(
			screen
				.getByRole("link", { name: /view audit report/i })
				.querySelector("svg"),
		).not.toBeNull();

		expect(screen.getByText("Non-Custodial")).toBeDefined();
		expect(screen.getByText("No Admin Keys to User Funds")).toBeDefined();
		expect(
			screen
				.getByRole("link", { name: /view contracts/i })
				.getAttribute("href"),
		).toBe("/contracts");
		expect(
			screen
				.getByRole("link", { name: /view contracts/i })
				.querySelector("svg"),
		).not.toBeNull();

		expect(screen.getByText("Withdraw Anytime")).toBeDefined();
		expect(screen.getByText("No Lockups. No Queues.")).toBeDefined();
		expect(
			screen
				.getByRole("link", { name: /read documentation/i })
				.getAttribute("href"),
		).toBe("/docs");
		expect(
			screen
				.getByRole("link", { name: /read documentation/i })
				.querySelector("svg"),
		).not.toBeNull();
	});
});
