import Image from "next/image";
import { resolveMediaUrl } from "@/lib/cms/media";
import type { TeamMember } from "@/lib/cms/types";
import { isMedia } from "@/lib/cms/types";

interface TeamProps {
	headline: string;
	members: TeamMember[];
}

export default function Team({ headline, members }: TeamProps) {
	if (members.length === 0) return null;

	return (
		<section className="container mx-auto mt-16 rounded-2xl bg-[#0A0A0A] py-12 md:mt-32 md:py-24">
			<div className="px-5 md:px-12">
				<h2 className="font-display text-3xl leading-[110%] tracking-[0.02em] text-white sm:text-4xl md:text-5xl">
					{headline}
				</h2>

				<div className="mt-8 grid grid-cols-2 gap-4 sm:gap-6 md:mt-12 md:gap-8 lg:grid-cols-3">
					{members.map((member) => {
						const photo = isMedia(member.photo) ? member.photo : null;
						if (!photo?.url) return null;

						const photoUrl = resolveMediaUrl(photo.url);

						return (
							<div key={member.id} className="space-y-3 md:space-y-4">
								<div className="relative aspect-[4/5] w-full overflow-hidden rounded-xl bg-white/10">
									<Image
										src={photoUrl}
										alt={member.name}
										fill
										className="object-cover grayscale"
										sizes="(max-width: 640px) 50vw, (max-width: 1024px) 50vw, 25vw"
									/>
								</div>

								<div className="space-y-0.5 md:space-y-1">
									<h3 className="font-sans font-medium text-sm text-white sm:text-base md:text-lg">
										{member.name}
									</h3>
									<p className="font-sans text-xs text-white/50 sm:text-sm">
										{member.role}
									</p>
								</div>
							</div>
						);
					})}
				</div>
			</div>
		</section>
	);
}
