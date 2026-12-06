import traceback

import requests
import json
import urllib.request, urllib.error
import os
import glob
import subprocess
import time

from gtts import gTTS
import playsound

from settings import config, resolve_path
from util import queue_pop_next_match, statefile

requests.adapters.DEFAULT_RETRIES = 500000000

temp_path = os.path.join(resolve_path(config.player.temp_folder), '')
api_url = config.aiarena.api_url.rstrip('/')
auth_headers = {'Authorization': "Token " + config.aiarena.api_token}

if not os.path.exists(temp_path):
    os.makedirs(temp_path)

already_visited = []


def get_bot_data_by_name(bot_name):
    r = requests.get(f'{api_url}/bots/?name={bot_name}',
                     headers=auth_headers)
    data = json.loads(r.text)
    return data


def retrieve_round_data(round_id):
    r = requests.get(f'{api_url}/rounds/{round_id}', headers=auth_headers)
    data = json.loads(r.text)
    return data


def get_competition_participations_data(bot_id, competition):
    r = requests.get(f'{api_url}/competition-participations/?bot={bot_id}&competition={competition}',
                     headers=auth_headers)
    data = json.loads(r.text)
    return data


def retrieve_match_data(match_id):
    r = requests.get(f'{api_url}/matches/{match_id}', headers=auth_headers)
    data = json.loads(r.text)
    return data


def retrieve_map_data(map_id):
    r = requests.get(f'{api_url}/maps/{map_id}', headers=auth_headers)
    data = json.loads(r.text)
    return data


def download_map(map_data):
    map_save_location = os.path.join(resolve_path(config.sc2.maps_folder), f"{map_data['name']}.Sc2Map")

    try:
        urllib.request.urlretrieve(map_data["file"], map_save_location)
    except urllib.error.URLError as e:
        print(e)
        return False

    return True


def startbattle():
    # delete temp files
    tempfilelist = glob.glob(os.path.join(temp_path, "*.*"))
    for tempfile in tempfilelist:
        os.remove(tempfile)

    queued_match_id = queue_pop_next_match()
    if queued_match_id is not None:
        print(f"Playing queued match id: {queued_match_id}")
        r = requests.get(f'{api_url}/results/?match={queued_match_id}',
                         headers=auth_headers)
        data = json.loads(r.text)
        battle = data['results'][0]
        already_visited.append(battle['match'])
    else:
        print("No matches queued. Searching for a recent replay.")
        # get replay from API
        r = requests.get(f'{api_url}/stream/next-replay/',
                         headers=auth_headers)
        data = json.loads(r.text)

        # If there is no new games, reset.
        found_new_game = False
        for battle in reversed(data['results']):
            if battle['match'] not in already_visited:
                already_visited.append(battle['match'])
                found_new_game = True
                break
        if not found_new_game:
            already_visited.clear()
            print("All matches viewed - resetting.")
            return

    # define a few vars for easier handling
    match = battle['match']
    replayfile = str(battle['replay_file'])
    if replayfile == "None":
        print("Replay file was None!")
        return
    bot1_name = str(battle['bot1_name'])
    bot2_name = str(battle['bot2_name'])
    match_data = retrieve_match_data(match)
    round_data = retrieve_round_data(match_data["round"])
    bot1_data = get_bot_data_by_name(bot1_name)["results"][0]
    bot2_data = get_bot_data_by_name(bot2_name)["results"][0]

    map_data = retrieve_map_data(match_data["map"])

    print(bot1_name + " vs " + bot2_name)

    f = open(statefile, "w")
    f.write(f"Match: {config.aiarena.site_url.rstrip('/')}/matches/{match}/\n")

    if "competition" in round_data:
        bot1_competition_data = \
        get_competition_participations_data(bot1_data["id"], round_data["competition"])["results"][0]
        bot2_competition_data = \
        get_competition_participations_data(bot2_data["id"], round_data["competition"])["results"][0]
        f.write("{0: <20} ELO: {1} WIN: {2:.2%}\n".format(bot1_name, str(bot1_competition_data["elo"]),
                                                          bot1_competition_data["win_perc"] / 100.0))
        f.write("{0: <20} ELO: {1} WIN: {2:.2%}\n".format(bot2_name, str(bot2_competition_data["elo"]),
                                                          bot2_competition_data["win_perc"] / 100.0))
    else:
        f.write("{0: <20} ELO: N/A WIN: N/A\n".format(bot1_name))
        f.write("{0: <20} ELO: N/A WIN: N/A\n".format(bot2_name))

    f.close()

    if not download_map(map_data):
        print("Map download failed.")
        return

    # .SC2Replay (upper case) as on the live machine - see install notes
    replaysave = temp_path + str(match) + ".SC2Replay"

    # download replay
    try:
        urllib.request.urlretrieve(replayfile, replaysave)
    except urllib.error.URLError as e:
        print(e)
        return

    # print replay data to CLI
    print("Match " + str(match))
    print("----------\n")

    # remove chat
    removechatcmd = [resolve_path(config.player.replay_chat_remove), replaysave]
    print("Running command:\n" + subprocess.list2cmdline(removechatcmd))
    subprocess.run(removechatcmd)

    # Text to speech match announcement
    tts = gTTS(str(battle['bot1_name']) + " versus " + str(battle['bot2_name']), lang=config.player.tts_language)
    tts_file_name = os.path.join(os.path.abspath(os.getcwd()), 'current_game.mp3')
    tts.save(tts_file_name)
    playsound.playsound(tts_file_name)
    os.remove(tts_file_name)

    # run Observer
    # Same arguments as the live stream machine: -pa is the replay *file*, SC2 path goes after "--"
    cmd = [config.observer.java, "-jar", resolve_path(config.observer.jar), *config.observer.args,
           f"-pa={replaysave}"]
    if getattr(config.sc2, 'data_version', None):
        cmd.append(f"-da={config.sc2.data_version}")
    if getattr(config.sc2, 'executable', None):
        cmd += ["--", "-e", resolve_path(config.sc2.executable)]
    print("Running command:\n" + subprocess.list2cmdline(cmd))
    subprocess.run(cmd)


# Main Loop
while True:
    # os.system('cls')
    try:
        startbattle()
    except Exception as e:
        traceback.print_exc()
        print(f"Something failed! Trying again in {config.player.retry_seconds} seconds...")
        time.sleep(config.player.retry_seconds)
