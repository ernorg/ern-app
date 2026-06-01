import type { Meta, StoryObj } from "@storybook/react-vite";
import { Button } from "@ui/components/ui/button";
import {
	Card,
	CardContent,
	CardDescription,
	CardFooter,
	CardHeader,
	CardTitle,
} from "@ui/components/ui/card";

const meta = {
	title: "Components/Display/Card",
	component: Card,
	args: {
		size: "default",
	},
	argTypes: {
		size: {
			control: "select",
			options: ["default", "sm"],
			description: "The size of the card",
		},
	},
} satisfies Meta<typeof Card>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	render: (args) => (
		<Card {...args} className="w-80">
			<CardHeader>
				<CardTitle>Card Title</CardTitle>
				<CardDescription>Card description goes here.</CardDescription>
			</CardHeader>
			<CardContent>
				<p>Card content with some example text.</p>
			</CardContent>
			<CardFooter>
				<Button>Action</Button>
			</CardFooter>
		</Card>
	),
};

export const WithAction: Story = {
	render: () => (
		<Card className="w-80">
			<CardHeader>
				<CardTitle>Card with Action</CardTitle>
				<CardDescription>This card has a call to action.</CardDescription>
			</CardHeader>
			<CardContent>
				<p>Some content that explains what this card is about.</p>
			</CardContent>
			<CardFooter className="flex justify-between">
				<Button variant="soft">Cancel</Button>
				<Button>Continue</Button>
			</CardFooter>
		</Card>
	),
};
