/*
 * cdstop.c - CD-DA stop check through the CD control call.
 *
 * Plays the disc through the CD control call (the DOS driver command
 * interface of CDDEV.SYS / CDDRV.SYS / SUSIE.x, internal commands
 * $8000-$800A), then issues StopAudio ($8003) the same way SXCDP and
 * WORD MAKER SX-68K do, and reports whether playback actually stopped.
 *
 * This is the same path those programs use: the driver converts the
 * Stop request into a START STOP UNIT command.  On pix68k before the
 * fix the tone keeps playing; after the fix it stops.
 *
 * Usage: cdstop [drive:]     (default drive is d:, as in
 *                             pix68k-cdda-starter)
 *
 * Build (elf2x68k / m68k-xelf):
 *   m68k-xelf-gcc -Wall -O2 -o CDSTOP.X cdstop.c
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <x68k/dos.h>
#include <x68k/iocs.h>

typedef unsigned char u8;

static u8 buf[512];

static int ctrl(int drive, int cmd)
{
    memset(buf, 0, sizeof(buf));
    return _dos_ioctrlfdctl(drive, cmd, (char *)buf);
}

static void wait_sec(int sec)
{
    long t0 = _iocs_ontime().sec;
    while (_iocs_ontime().sec - t0 < sec * 100)
        ;
}

/* ReadSubChannel ($8004): buf[0] = state (0 = playing, 1 = not),
 * buf[2] = track, buf[4..5] = relative M:S.  Returns state or -1. */
static int sub_state(int drive, int *track, int *rel_m, int *rel_s)
{
    if (ctrl(drive, 0x8004) < 0)
        return -1;
    *track = buf[2];
    *rel_m = buf[4];
    *rel_s = buf[5];
    return buf[0];
}

int main(int argc, char *argv[])
{
    int drive = 4;              /* d: (ioctrlfdctl drive arg is 1-based) */
    int first, last, i, r, state, track, rel_m, rel_s;
    u8 start_msf[3], end_msf[3];

    if (argc >= 2) {
        int c = argv[1][0];
        if (c >= 'a' && c <= 'z')
            c -= 32;
        drive = c - 'A' + 1;
    }

    printf("CDSTOP: CD-DA stop check via CD control call (drive %c:)\r\n",
           'A' + drive - 1);

    r = ctrl(drive, 0x8007);    /* SCSI ID / LUN */
    printf("driver check ($8007) -> %d\r\n", r);
    if (r < 0) {
        printf("No CD driver answered. Is CDDRV.SYS resident and is\r\n");
        printf("the drive letter right? (pix68k-cdda-starter: d:)\r\n");
        return 1;
    }

    r = ctrl(drive, 0x8000);    /* ReadTOC */
    if (r < 0) {
        printf("ReadTOC ($8000) -> %d\r\n", r);
        return 1;
    }
    first = buf[0];
    last = buf[1];
    memcpy(end_msf, buf + 2, 3);        /* lead-out MSF */
    printf("disc: tracks %d-%d, lead-out %d:%02d:%02d\r\n",
           first, last, end_msf[0], end_msf[1], end_msf[2]);

    /* start at the first audio track (entry flag byte: 0 = audio) */
    memcpy(start_msf, buf + 6, 3);
    for (i = 0; i < last - first + 1 && i < 99; i++) {
        if (buf[6 + i * 4 + 3] == 0) {
            memcpy(start_msf, buf + 6 + i * 4, 3);
            printf("first audio track: %d at %d:%02d:%02d\r\n",
                   first + i, start_msf[0], start_msf[1], start_msf[2]);
            break;
        }
    }

    memset(buf, 0, sizeof(buf));
    memcpy(buf, start_msf, 3);
    memcpy(buf + 4, end_msf, 3);
    r = _dos_ioctrlfdctl(drive, 0x8001, (char *)buf);   /* PlayAudio */
    printf("PlayAudio ($8001) -> %d, playing for 4 seconds...\r\n", r);
    if (r < 0)
        return 1;
    wait_sec(4);
    state = sub_state(drive, &track, &rel_m, &rel_s);
    printf("  subchannel: state=%d track=%d rel=%d:%02d\r\n",
           state, track, rel_m, rel_s);

    r = ctrl(drive, 0x8003);    /* StopAudio */
    printf("StopAudio ($8003) -> %d, waiting 2 seconds...\r\n", r);
    wait_sec(2);
    state = sub_state(drive, &track, &rel_m, &rel_s);
    printf("  subchannel: state=%d track=%d rel=%d:%02d\r\n",
           state, track, rel_m, rel_s);
    wait_sec(2);
    state = sub_state(drive, &track, &rel_m, &rel_s);
    printf("  subchannel: state=%d track=%d rel=%d:%02d\r\n",
           state, track, rel_m, rel_s);

    if (state == 0)
        printf("RESULT: STILL PLAYING - the stop request did not stop "
               "playback.\r\n");
    else
        printf("RESULT: STOPPED - playback stopped as requested.\r\n");
    return state == 0 ? 2 : 0;
}
