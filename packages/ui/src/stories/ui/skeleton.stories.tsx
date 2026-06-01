import type { Meta, StoryObj } from "@storybook/react-vite";
import { Skeleton } from "@ui/components/ui/skeleton";

const meta = {
	title: "Components/Display/Skeleton",
	component: Skeleton,
	args: {
		className: "h-4 w-[200px]",
	},
	argTypes: {
		className: {
			control: "text",
			description: "CSS classes for sizing and styling",
		},
	},
} satisfies Meta<typeof Skeleton>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	render: (args) => <Skeleton {...args} />,
};

export const Card: Story = {
	render: () => (
		<div className="flex items-center gap-4">
			<Skeleton className="size-12 rounded-full" />
			<div className="space-y-2">
				<Skeleton className="h-4 w-[200px]" />
				<Skeleton className="h-4 w-[150px]" />
			</div>
		</div>
	),
};

export const Text: Story = {
	render: () => (
		<div className="space-y-2">
			<Skeleton className="h-4 w-full" />
			<Skeleton className="h-4 w-4/5" />
			<Skeleton className="h-4 w-3/5" />
		</div>
	),
};
