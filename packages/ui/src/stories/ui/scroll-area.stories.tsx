import type { Meta, StoryObj } from "@storybook/react-vite";
import { ScrollArea } from "@ui/components/ui/scroll-area";

const meta = {
	title: "Components/Layout/Scroll Area",
	component: ScrollArea,
} satisfies Meta<typeof ScrollArea>;

export default meta;
type Story = StoryObj<typeof meta>;

const tags = Array.from({ length: 50 }).map((_, i) => `Item ${i + 1}`);

export const Default: Story = {
	render: () => (
		<ScrollArea className="h-72 w-48 rounded-md border">
			<div className="p-4">
				<h4 className="mb-4 font-medium text-sm leading-none">Tags</h4>
				{tags.map((tag) => (
					<div className="py-1.5 text-sm" key={tag}>
						{tag}
					</div>
				))}
			</div>
		</ScrollArea>
	),
};
