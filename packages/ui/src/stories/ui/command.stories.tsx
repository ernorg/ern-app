import {
	Calculator,
	CalendarBlank,
	Gear,
	Smiley,
	User,
} from "@phosphor-icons/react";
import type { Meta, StoryObj } from "@storybook/react-vite";
import {
	Command,
	CommandEmpty,
	CommandGroup,
	CommandGroupLabel,
	CommandInput,
	CommandItem,
	CommandList,
	CommandSeparator,
	CommandShortcut,
} from "@ui/components/ui/command";

const meta = {
	title: "Components/Navigation/Command",
	component: Command,
} satisfies Meta<typeof Command>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	render: () => (
		<Command className="w-96 rounded-lg border shadow-md">
			<CommandInput placeholder="Type a command or search..." />
			<CommandList>
				<CommandEmpty>No results found.</CommandEmpty>
				<CommandGroup>
					<CommandGroupLabel>Suggestions</CommandGroupLabel>
					<CommandItem value="calendar">
						<CalendarBlank />
						Calendar
					</CommandItem>
					<CommandItem value="emoji">
						<Smiley />
						Search Emoji
					</CommandItem>
					<CommandItem value="calculator">
						<Calculator />
						Calculator
					</CommandItem>
				</CommandGroup>
				<CommandSeparator />
				<CommandGroup>
					<CommandGroupLabel>Settings</CommandGroupLabel>
					<CommandItem value="profile">
						<User />
						Profile
						<CommandShortcut>⌘P</CommandShortcut>
					</CommandItem>
					<CommandItem value="settings">
						<Gear />
						Settings
						<CommandShortcut>⌘S</CommandShortcut>
					</CommandItem>
				</CommandGroup>
			</CommandList>
		</Command>
	),
};
