import os
import subprocess

from twitchio.ext import commands
from pynput.keyboard import Key, Controller
import time
from settings import config
from util import queue_match_replay, get_queue, is_match_id, statefile


class Bot(commands.Bot):
    def __init__(self):
        # Initialise our Bot with our access token, prefix and a list of channels to join on boot...
        # prefix can be a callable, which returns a list of strings or a string...
        # initial_channels can also be a callable which returns a list of strings...
        super().__init__(
            token=config.twitch.irc_token,
            client_id=config.twitch.client_id,
            nick=config.twitch.nick,
            prefix=config.twitch.prefix,
            initial_channels=[config.twitch.channel]
        )

    # Register an event with the bot
    async def event_ready(self):
        print(f'Ready | {self.nick}')

    async def event_message(self, message):
        # Messages with echo set to True are messages sent by the bot...
        # For now we just want to ignore them...
        if message.echo:
            return

        # Print the contents of our message to console...
        print(message.content)

        # Since we have commands and are overriding the default `event_message`
        # We must let the bot know we want to handle and invoke our commands...
        await self.handle_commands(message)

    # Register a command with the bot

    # Display a help command in chat
    @commands.command(name='help', aliases=['h', 'commands'])
    async def help_command(self, ctx: commands.Context):
        p = config.twitch.prefix
        help_message = f"""{p}help - Display this message
        Aliases: h, commands
    
        {p}link - Request the current match's website link to be pasted into chat.
        Aliases: l
    
        {p}next - Request to move on to the next game
        Aliases: n
    
        {p}queue {{GAME ID}}[, MORE IDs, ...]- Queue a game from AIArena to the queue using its game ID.
        Aliases: q
    
        {p}restart - Restart the OBS stream.
        Aliases: r
        """
        await ctx.send(f'Here you go {ctx.author.name}\n\n{help_message}')

    @commands.command(name='restart', aliases=['r'])
    async def restart_stream_command(self, ctx: commands.Context):
        # if ctx.author.is_mod:
        await ctx.send(f'Okay {ctx.author.name} - I will restart the stream! - Please wait')
        keyboard = Controller()
        # OBS hotkeys: Ctrl+<stop_stream_hotkey>, then Ctrl+<start_stream_hotkey>
        for i, hotkey in enumerate((config.obs.stop_stream_hotkey, config.obs.start_stream_hotkey)):
            if i:
                time.sleep(config.obs.restart_pause_seconds)
            keyboard.press(Key.ctrl)
            keyboard.press(hotkey)
            keyboard.release(hotkey)
            keyboard.release(Key.ctrl)

    @commands.command(name='next', aliases=['n'])
    async def next_command(self, ctx: commands.Context):
        # if ctx.author.is_mod:
        await ctx.send(f'Okay {ctx.author.name} - I will restart Sc2! - Please wait')
        for process_name in config.sc2.process_names:
            subprocess.run(["taskkill", "/f", "/im", process_name])
        # AutoObserver runs as java.exe, so match it by command line
        jar_name = os.path.basename(config.observer.jar)
        subprocess.run(["powershell", "-NoProfile", "-Command",
                        "Get-CimInstance Win32_Process | Where-Object { $_.Name -like 'java*.exe' -and "
                        f"$_.CommandLine -like '*{jar_name}*' }} | "
                        "ForEach-Object { Stop-Process -Id $_.ProcessId -Force }"])

    @commands.command(name='queue', aliases=['q'])
    async def queue_match_command(self, ctx: commands.Context):
        # if ctx.author.is_mod:
        content = ctx.message.content
        for command in (f'{config.twitch.prefix}queue ', f'{config.twitch.prefix}q '):
            if content.startswith(command):
                match_id = content[len(command):].strip()
                break
        else:  # empty command
            queue = get_queue()
            await ctx.send(f'Current queue:\n' + queue)
            return

        if is_match_id(match_id):
            queue_match_replay(int(match_id))
            await ctx.send(f'Match ID {match_id} queued')
        else:
            await ctx.send(f'Sorry {ctx.author.name}, please supply a valid match id.')

    @commands.command(name='link', aliases=['l'])
    async def queue_command(self, ctx: commands.Context):
        """Loads the statefile content, which contains a link to the current match."""
        with open(statefile, 'r') as file:
            data = file.read()
            await ctx.send(data)


bot = Bot()
bot.run()
