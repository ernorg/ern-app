import type { Meta, StoryObj } from "@storybook/react-vite";
import { Calendar } from "@ui/components/ui/calendar";

const meta = {
	title: "Components/Forms/Calendar",
	component: Calendar,
} satisfies Meta<typeof Calendar>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	render: () => <Calendar className="rounded-md border" mode="single" />,
};
