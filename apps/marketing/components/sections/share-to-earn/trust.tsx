"use client";

import InfrastructureLogos from "@/components/shared/infrastructure-logos";
import TrustFeatures from "@/components/shared/trust-features";

export default function Trust() {
	return (
		<section className="container mx-auto mt-24 px-4 sm:px-6 md:mt-32 lg:px-8">
			<TrustFeatures columns={4} />

			<div className="mt-24">
				<InfrastructureLogos />
			</div>
		</section>
	);
}
