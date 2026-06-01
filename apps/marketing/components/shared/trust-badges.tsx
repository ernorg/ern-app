"use client";

import Link from "next/link";
import { useTranslations } from "next-intl";

const AUDITS = [
	{
		name: "Halborn",
		reportUrl: "https://github.com/ernorg/audits/",
	},
	{
		name: "CREED",
		reportUrl: "https://github.com/ernorg/audits/",
	},
];

interface TrustBadgesProps {
	variant?: "light" | "dark";
}

export default function TrustBadges({ variant = "light" }: TrustBadgesProps) {
	const t = useTranslations();
	const textColor = variant === "light" ? "text-white/50" : "text-black/40";
	const linkColor =
		variant === "light"
			? "text-white/70 hover:text-white"
			: "text-black/60 hover:text-black";

	return (
		<div className="flex items-center gap-1.5">
			<span className={`font-sans text-sm md:text-xs ${textColor}`}>
				{t("components_shared_trust_badges_audited_by")}
			</span>
			<div className="flex items-center gap-1">
				{AUDITS.map((audit, index) => (
					<span key={audit.name} className="flex items-center gap-1">
						<Link
							href={audit.reportUrl}
							target="_blank"
							rel="noopener noreferrer"
							className={`font-sans text-sm md:text-xs font-medium transition-colors ${linkColor}`}
							title={t("components_shared_trust_badges_view_audit_report", {
								audit: audit.name,
							})}
						>
							{audit.name}
						</Link>
						{index < AUDITS.length - 1 && (
							<span className={`font-sans text-sm md:text-xs ${textColor}`}>
								&
							</span>
						)}
					</span>
				))}
			</div>
		</div>
	);
}
