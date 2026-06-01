import type { Meta, StoryObj } from "@storybook/react-vite";
import { Logo } from "@ui/components/ui/logo";

const meta = {
	title: "Components/Brand/Logo",
	component: Logo,
	args: {
		variant: "full",
		size: "default",
	},
	argTypes: {
		variant: {
			control: "select",
			options: ["full", "icon"],
			description: "Full logo with text or icon only",
		},
		size: {
			control: "select",
			options: ["xs", "sm", "default", "lg", "xl"],
			description: "The size of the logo",
		},
	},
} satisfies Meta<typeof Logo>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {};

export const IconOnly: Story = {
	args: {
		variant: "icon",
	},
};

export const Sizes: Story = {
	render: () => (
		<div className="flex flex-wrap items-end gap-6">
			<div className="flex flex-col items-center gap-2">
				<Logo size="xs" />
				<span className="text-muted-foreground text-xs">xs</span>
			</div>
			<div className="flex flex-col items-center gap-2">
				<Logo size="sm" />
				<span className="text-muted-foreground text-xs">sm</span>
			</div>
			<div className="flex flex-col items-center gap-2">
				<Logo size="default" />
				<span className="text-muted-foreground text-xs">default</span>
			</div>
			<div className="flex flex-col items-center gap-2">
				<Logo size="lg" />
				<span className="text-muted-foreground text-xs">lg</span>
			</div>
			<div className="flex flex-col items-center gap-2">
				<Logo size="xl" />
				<span className="text-muted-foreground text-xs">xl</span>
			</div>
		</div>
	),
};

export const IconSizes: Story = {
	render: () => (
		<div className="flex flex-wrap items-end gap-6">
			<div className="flex flex-col items-center gap-2">
				<Logo size="xs" variant="icon" />
				<span className="text-muted-foreground text-xs">xs</span>
			</div>
			<div className="flex flex-col items-center gap-2">
				<Logo size="sm" variant="icon" />
				<span className="text-muted-foreground text-xs">sm</span>
			</div>
			<div className="flex flex-col items-center gap-2">
				<Logo size="default" variant="icon" />
				<span className="text-muted-foreground text-xs">default</span>
			</div>
			<div className="flex flex-col items-center gap-2">
				<Logo size="lg" variant="icon" />
				<span className="text-muted-foreground text-xs">lg</span>
			</div>
			<div className="flex flex-col items-center gap-2">
				<Logo size="xl" variant="icon" />
				<span className="text-muted-foreground text-xs">xl</span>
			</div>
		</div>
	),
};

export const OnDarkBackground: Story = {
	render: () => (
		<div className="flex flex-col gap-6">
			<div className="flex items-center gap-6 rounded-lg bg-zinc-900 p-6 text-white">
				<Logo />
				<Logo variant="icon" />
			</div>
			<div className="flex items-center gap-6 rounded-lg bg-zinc-100 p-6 text-zinc-900">
				<Logo />
				<Logo variant="icon" />
			</div>
		</div>
	),
};

export const CustomClassName: Story = {
	render: () => (
		<div className="flex flex-col gap-4">
			<Logo className="h-20" />
			<Logo className="h-16 w-16" variant="icon" />
		</div>
	),
};
