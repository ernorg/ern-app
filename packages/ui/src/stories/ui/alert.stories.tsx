import {
	CheckCircle,
	Info,
	Warning,
	WarningCircle,
} from "@phosphor-icons/react";
import type { Meta, StoryObj } from "@storybook/react-vite";
import { Alert, AlertDescription, AlertTitle } from "@ui/components/ui/alert";

const meta = {
	title: "Components/Feedback/Alert",
	component: Alert,
	args: {
		variant: "default",
	},
	argTypes: {
		variant: {
			control: "select",
			options: ["default", "error", "info", "success", "warning"],
			description: "The visual style of the alert",
		},
	},
} satisfies Meta<typeof Alert>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	args: {
		variant: "default",
	},
	render: (args) => (
		<Alert {...args} className="w-96">
			<Info />
			<AlertTitle>Information</AlertTitle>
			<AlertDescription>
				This is an informational alert message.
			</AlertDescription>
		</Alert>
	),
};

export const ErrorVariant: Story = {
	args: {
		variant: "error",
	},
	render: (args) => (
		<Alert {...args} className="w-96">
			<WarningCircle />
			<AlertTitle>Error</AlertTitle>
			<AlertDescription>
				Something went wrong. Please try again.
			</AlertDescription>
		</Alert>
	),
};

export const Variants: Story = {
	render: () => (
		<div className="flex w-96 flex-col gap-4">
			<Alert>
				<Info />
				<AlertTitle>Default</AlertTitle>
				<AlertDescription>This is a default alert message.</AlertDescription>
			</Alert>
			<Alert variant="info">
				<Info />
				<AlertTitle>Info</AlertTitle>
				<AlertDescription>
					This is an informational alert message.
				</AlertDescription>
			</Alert>
			<Alert variant="success">
				<CheckCircle />
				<AlertTitle>Success</AlertTitle>
				<AlertDescription>
					Your action was completed successfully.
				</AlertDescription>
			</Alert>
			<Alert variant="warning">
				<Warning />
				<AlertTitle>Warning</AlertTitle>
				<AlertDescription>
					Please review this important information.
				</AlertDescription>
			</Alert>
			<Alert variant="error">
				<WarningCircle />
				<AlertTitle>Error</AlertTitle>
				<AlertDescription>
					Something went wrong. Please try again.
				</AlertDescription>
			</Alert>
		</div>
	),
};
