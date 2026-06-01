import type { Meta, StoryObj } from "@storybook/react-vite";
import { Button } from "@ui/components/ui/button";
import {
	Popover,
	PopoverContent,
	PopoverDescription,
	PopoverHeader,
	PopoverTitle,
	PopoverTrigger,
} from "@ui/components/ui/popover";

const meta = {
	title: "Components/Overlay/Popover",
	component: Popover,
} satisfies Meta<typeof Popover>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	render: () => (
		<Popover>
			<PopoverTrigger render={<Button variant="soft" />}>
				Open Popover
			</PopoverTrigger>
			<PopoverContent>
				<PopoverHeader>
					<PopoverTitle>Popover Title</PopoverTitle>
					<PopoverDescription>
						This is a popover with some descriptive content.
					</PopoverDescription>
				</PopoverHeader>
				<p>Additional popover content goes here.</p>
			</PopoverContent>
		</Popover>
	),
};
