"use client";

import { CtaSection } from "@ui/components/marketing/cta-section";
import { Button } from "@ui/components/ui/button";
import { useTranslations } from "next-intl";
// Featurebase contact CTA temporarily disabled.
// import { openMessenger } from "@/lib/featurebase";

export default function SiteCta() {
	const t = useTranslations();

	return (
		<CtaSection
			actions={
				<>
					<Button
						colorScheme="secondary"
						render={
							// biome-ignore lint/a11y/useAnchorContent: content provided by Button
							<a href="https://use.ern.app" />
						}
						size="lg"
						variant="solid"
					>
						{t("components_cta_primary")}
					</Button>
					{/* Featurebase contact CTA temporarily disabled.
					<Button
						colorScheme="secondary"
						onClick={openMessenger}
						size="lg"
						variant="soft"
					>
						{t("components_cta_secondary")}
					</Button>
					*/}
				</>
			}
			eyebrow={t("components_cta_eyebrow")}
			heading={t("components_cta_heading")}
		/>
	);
}
