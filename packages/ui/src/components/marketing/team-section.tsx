import { cn } from "@ui/lib/utils";
import type { ReactNode } from "react";
import { Eyebrow } from "./eyebrow";
import { Heading } from "./heading";

interface TeamMember {
	/** Unique key for the member */
	id: string;
	/** Full name */
	name: string;
	/** Role / title */
	role: string;
	/** Photo element — typically a Next.js Image or img tag */
	photo: ReactNode;
}

interface TeamSectionProps {
	/** Section heading */
	heading: string;
	/** Optional eyebrow above heading */
	eyebrow?: string;
	/** Array of team members to display */
	members: TeamMember[];
	/** Additional className for layout positioning */
	className?: string;
}

function TeamSection({
	heading,
	eyebrow,
	members,
	className,
}: TeamSectionProps) {
	if (members.length === 0) return null;

	return (
		<section className={cn("bg-card py-20 md:py-28", className)}>
			<div className="container">
				{/* Header */}
				<div className="flex flex-col gap-5">
					{eyebrow && <Eyebrow as="p">{eyebrow}</Eyebrow>}
					<Heading as="h2" size="xl">
						{heading}
					</Heading>
				</div>

				{/* Grid */}
				<div className="mt-12 grid grid-cols-2 gap-4 sm:gap-6 md:mt-16 md:gap-8 lg:grid-cols-3 xl:grid-cols-4">
					{members.map((member) => (
						<div key={member.id} className="flex flex-col gap-3">
							<div className="relative aspect-[4/5] w-full overflow-hidden rounded-sm bg-muted grayscale">
								{member.photo}
							</div>
							<div className="flex flex-col gap-1">
								<Heading as="h3" size="base">
									{member.name}
								</Heading>
								<Eyebrow>{member.role}</Eyebrow>
							</div>
						</div>
					))}
				</div>
			</div>
		</section>
	);
}

export {
	TeamSection,
	type TeamSectionProps,
	type TeamMember as TeamSectionMember,
};
