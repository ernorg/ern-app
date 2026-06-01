import type { OpenGraphParams } from "@/lib/opengraph";

type OgBaseProps = OpenGraphParams & {
	siteName: string;
	siteTagline: string;
};

/**
 * White Ern logo (icon + wordmark) for warm/orange backgrounds.
 * Uses clipPath instead of mask for Satori compatibility.
 */
const ernLogoWhiteSvg = `data:image/svg+xml,${encodeURIComponent(`<svg width="86" height="29" viewBox="0 0 86 29" fill="none" xmlns="http://www.w3.org/2000/svg"><defs><clipPath id="c"><path d="M0 25.42C0 13.624 9.563 4.061 21.359 4.061H24V28.061H0V25.42Z"/></clipPath></defs><g clip-path="url(#c)"><path d="M24 25.19H53.397V28.061H28.022L49.9 40.693L48.464 43.18L26.486 30.49L39.19 52.494L36.704 53.93L24 31.925V57.346H21.129V28.061H-8.268V25.19H17.307L-4.839 12.404L-3.404 9.918L18.642 22.647L5.928 0.625L8.415-0.811L21.129 21.212V-4.204H24V25.19Z" fill="white"/></g><path d="M32.933 28.061H29.045V3.941H32.933V28.061ZM46.289 28.061H30.233V24.533H46.289V28.061ZM45.749 17.693H30.233V14.165H45.749V17.693ZM46.289 7.433H30.233V3.941H46.289V7.433Z" fill="white"/><path d="M52.453 28.061H48.565V10.061H52.129V15.065L52.453 15.245V28.061ZM52.453 16.397H51.553V12.905H52.309C52.669 12.065 53.257 11.345 54.073 10.745C54.913 10.121 55.993 9.809 57.313 9.809C58.585 9.809 59.593 10.085 60.337 10.637C61.105 11.189 61.657 11.921 61.993 12.833C62.329 13.745 62.497 14.765 62.497 15.893V17.081H58.609V16.361C58.609 15.161 58.405 14.321 57.997 13.841C57.589 13.361 56.821 13.121 55.693 13.121C54.517 13.121 53.677 13.373 53.173 13.877C52.693 14.357 52.453 15.197 52.453 16.397Z" fill="white"/><path d="M80.5 28.061H76.612V17.657C76.612 16.073 76.312 14.933 75.712 14.237C75.112 13.517 73.984 13.157 72.328 13.157C71.272 13.157 70.408 13.313 69.736 13.625C69.064 13.913 68.56 14.393 68.224 15.065C67.888 15.713 67.72 16.601 67.72 17.729H67.036L66.712 13.517H67.576C67.84 12.869 68.236 12.269 68.764 11.717C69.292 11.165 69.964 10.709 70.78 10.349C71.62 9.989 72.616 9.809 73.768 9.809C75.328 9.809 76.6 10.109 77.584 10.709C78.568 11.309 79.3 12.137 79.78 13.193C80.26 14.249 80.5 15.461 80.5 16.829V28.061ZM67.72 28.061H63.832V10.169H67.396V15.533L67.72 15.713V28.061Z" fill="white"/></svg>`)}`;

/**
 * Ern icon (clipped star — the full rounded-corner logo shape).
 * White fill at low opacity for decorative use.
 */
const ernIconDecorativeSvg = `data:image/svg+xml,${encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none"><defs><clipPath id="s"><path d="M0 21.359C0 9.563 9.563 0 21.359 0H24V24H0V21.359Z"/></clipPath></defs><g clip-path="url(#s)"><path d="M24 21.129H53.397V24H28.022L49.9 36.632L48.464 39.118L26.486 26.429L39.19 48.433L36.704 49.868L24 27.863V53.284H21.129V24H-8.268V21.129H17.307L-4.839 8.343L-3.404 5.857L18.642 18.585L5.928-3.436L8.415-4.872L21.129 17.151V-8.265H24V21.129Z" fill="white"/></g></svg>`)}`;

export const OgBase = ({ title, description, siteTagline }: OgBaseProps) => {
	return (
		<div
			style={{
				height: "100%",
				width: "100%",
				display: "flex",
				flexDirection: "column",
				fontFamily: "Inter",
				position: "relative",
				overflow: "hidden",
				// Warm diagonal gradient matching the hero: saturated orange → peach → cream
				background:
					"linear-gradient(135deg, #E85A20 0%, #EC662C 22%, #EF7A3A 40%, #F18C4A 52%, #F4A060 62%, #F7B87E 72%, #FACFA0 82%, #FDE4CC 92%, #FFF5ED 100%)",
			}}
		>
			{/* Decorative Ern icon — bottom right with gap from edges */}
			<div
				style={{
					position: "absolute",
					bottom: "56px",
					right: "56px",
					display: "flex",
					opacity: 0.18,
				}}
			>
				{/* biome-ignore lint/performance/noImgElement: Satori requires <img> */}
				<img src={ernIconDecorativeSvg} alt="" width={320} height={320} />
			</div>

			{/* Content */}
			<div
				style={{
					display: "flex",
					flexDirection: "column",
					justifyContent: "space-between",
					height: "100%",
					padding: "56px",
					position: "relative",
				}}
			>
				{/* Logo */}
				<div style={{ display: "flex" }}>
					{/* biome-ignore lint/performance/noImgElement: Satori requires <img> */}
					<img src={ernLogoWhiteSvg} alt="" height={46} />
				</div>

				{/* Title + description — sized large for small thumbnail readability */}
				<div
					style={{
						display: "flex",
						flexDirection: "column",
						gap: "18px",
						maxWidth: "72%",
					}}
				>
					<p
						style={{
							fontSize: "5.8rem",
							fontWeight: 500,
							lineHeight: 1.05,
							letterSpacing: "0.01em",
							margin: 0,
							color: "#ffffff",
							fontFamily: "Clash Grotesk",
							textShadow: "0 2px 8px rgba(180,60,0,0.12)",
						}}
					>
						{title}
					</p>
					<p
						style={{
							fontSize: "1.95rem",
							lineHeight: 1.4,
							color: "rgba(255, 255, 255, 0.85)",
							margin: 0,
							textShadow: "0 1px 4px rgba(180,60,0,0.08)",
						}}
					>
						{description}
					</p>
				</div>

				{/* Footer */}
				<div style={{ display: "flex", alignItems: "center", gap: "12px" }}>
					<span
						style={{
							fontSize: "1.4rem",
							color: "#ffffff",
							fontWeight: 600,
							letterSpacing: "0.03em",
						}}
					>
						ern.app
					</span>
					<span
						style={{
							width: "4px",
							height: "4px",
							borderRadius: "50%",
							backgroundColor: "rgba(255, 255, 255, 0.45)",
						}}
					/>
					<span
						style={{
							fontSize: "1.4rem",
							color: "rgba(255, 255, 255, 0.6)",
						}}
					>
						{siteTagline}
					</span>
				</div>
			</div>
		</div>
	);
};
