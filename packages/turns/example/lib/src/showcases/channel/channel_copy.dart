// Message templates for #night-shift, one line each so they read as
// written.
// ignore_for_file: lines_longer_than_80_chars

const inesLines = [
  'Slewing to {target} now, starting with {frames} exposures in {filter}.',
  'Seeing settled at {seeing} arcsec, pushing {target} to the top of the queue.',
  'Wrapped {target} ahead of schedule, moving on to the backup list at {time}.',
  'Holding the queue until {time} while we wait for {target} to clear the dome shutter.',
  'Switching {target} over to {filter} while seeing holds around {seeing} arcsec.',
  'Night {n} observing plan is posted, heavy on {filter} fields before midnight.',
  'Anyone mind if I squeeze in {frames} short calibration frames on {target} before twilight?',
  'Dropping the faint field for now, {seeing} arcsec is too soft for narrowband.',
  'Re-centering {target} after that wind gust, guide star looks rock solid again.',
  'Taking a quick focus run at {time} before we commit to the long {filter} stack.',
  'Pushed {target} to tomorrow night, airmass is getting too high after {time}.',
  'Guide star drift looks clean on {target}, letting the full {frames} frame sequence run.',
  'Good call on holding off earlier, {target} is coming in sharp at {seeing} arcsec.',
  'Closing out night {n} queue at {time}, flats can start right after we park.',
];

const kofiLines = [
  'Filter wheel locked on {filter}, encoder readback looks clean.',
  'Dome shutter is open and tracking smooth for night {n}.',
  'Primary mirror temp is sitting at {temp} C, well matched to ambient air.',
  'Cryostat vacuum pressure is holding steady, no top-off needed until {time}.',
  'Cleared a brief jam on the {filter} slot, wheel homed fine on the second try.',
  'Mirror vents are running at full speed to bring the glass closer to {temp} C.',
  'Azimuth drive drew a tiny current spike during the slew to {target}, keeping an eye on it.',
  'Guide camera cooler is stable, ready for {frames} frames whenever Ines gives the word.',
  'Dome bogies sounded rough in {wind} km/h gusts, I will inspect the south track at dawn.',
  'Closed the mirror covers for five minutes while we check the shutter limit switch.',
  'Swapped the {filter} wheel back to home and re-indexed, zero offset error now.',
  'Cryostat fill finished at {time}, detector temperature is already back at setpoint.',
  'Secondary hexapod recalibrated for {target}, collimation residuals look tight.',
  'Parking the telescope and closing the dome slit at {time}, all interlocks green.',
];

const meiLines = [
  'All {frames} frames from {target} hit the archive, checksums verified.',
  'Pipeline flagged {bad} frames in the {filter} batch for satellite trails.',
  'Quick-look reduction on {target} is up, median FWHM matches {seeing} arcsec.',
  'Bias and {filter} dome flats for night {n} are calibrated and stacked.',
  'Sync to the main archive caught up at {time}, zero backlog left.',
  'Saw {bad} trailed exposures from that last slew, already excluded from the coadd.',
  'Signal-to-noise on {target} in {filter} looks great after {frames} exposures.',
  'Astrometric solution locked on {target} with sub-pixel residuals across the whole chip.',
  'Re-running the sky subtraction on {target}, the thin cloud patch threw off {bad} frames.',
  'Disk usage on the summit buffer is fine for night {n}, plenty of headroom.',
  'Night {n} logs and FITS headers are packaged, ready for morning transfer at {time}.',
  'Photometric zero point drifted slightly in {filter}, checking the extinction curve now.',
  'Pulled {bad} cosmic-ray hits out of the {target} stack before generating the preview.',
  'Master darks updated at {time}, automated reduction queue is completely clear.',
];

const tomaszLines = [
  'Fresh pot of coffee is on in the control room for night {n}.',
  'Backup generator passed its load check at {time}, fuel tank is topped off.',
  'Access road is clear down to the gate, watch for loose gravel near switchback four.',
  'Supply truck is scheduled for {time} tomorrow, send any parts requests before dawn.',
  'Dropped the spare nitrogen dewars outside the dome bay for Kofi.',
  'Dorm heaters are working fine with outside air down to {temp} C.',
  'Shift handover for night {n} is set for {time}, day crew is already confirmed.',
  'Checked the battery bank after the grid flicker, UPS held without a hiccup.',
  'Left sandwiches and fruit in the kitchen fridge before heading out to inspect the pump house.',
  'Wind rattling the west service door at {wind} km/h, latched it down tight.',
  'Road crew cleared the fallen branch past the lower bridge, commute down will be smooth.',
  'Running a quick walkaround of the generator shed at {time}, back in ten.',
  'Reminder to sign the night {n} safety log before heading to the dorms.',
  'Water pressure is back to normal in the residence wing after resetting the valve.',
];

const raviLines = [
  'Humidity just dipped to {hum}% and winds are steady at {wind} km/h.',
  'All-sky camera shows a clean horizon, zero cirrus moving in before {time}.',
  'Wind gusts touched {wind} km/h on the ridge, staying well under the close limit.',
  'Ambient temperature dropped to {temp} C, dew point spread still gives us plenty of margin.',
  'Thin marine layer sitting way down in the valley, summit stays dry at {hum}%.',
  'Seeing monitor is reading {seeing} arcsec, best stability we have had all week.',
  'Watch out around {time}, satellite loop shows a fast band of high clouds approaching.',
  'Humidity crept up to {hum}%, I will ping immediately if it crosses our threshold.',
  'Winds calmed to {wind} km/h from the northwest, great conditions for {target}.',
  'All-sky infrared channel is pitch black, photometric conditions across the whole sky.',
  'Seeing bounced to {seeing} arcsec for a few minutes, looks like upper-level shear passing through.',
  'Ridge mast logged {temp} C and {hum}% humidity at {time}, no frost risk tonight.',
  'Faint wisps showing up in the southwest on the all-sky cam, tracking their speed now.',
  'Forecast for night {n} holds dry through sunrise with light {wind} km/h breezes.',
];

const anyoneLines = [
  'On it.',
  'Copy that, thanks.',
  'Looks good from my end.',
  'Give me two minutes and I will check.',
  'Appreciate the heads up.',
  'Logged it on the shift sheet.',
  'Same here, seeing the same numbers.',
  'Good catch, glad we spotted that early.',
  'All clear here.',
  'Makes sense, let us roll with that.',
  'Heading over to check right now.',
  'Noted, I will keep an eye on it.',
];

const captionsLines = [
  'All-sky camera view at {time}, clear overhead.',
  'Primary mirror baffle check before night {n} opens.',
  'Milky Way crossing zenith at {seeing} arcsec seeing.',
  'Thin cirrus along the west ridge at {time}.',
  'Filter wheel bay open during {filter} inspection.',
  'Frost-free dome shutter under {temp} C summit air.',
  'Cryostat fill line and pressure gauge at {time}.',
  'Twilight glow above Cerro Alto after night {n}.',
];

const longLines = <String, List<String>>{
  'ines': [
    'Night {n} handover summary: we completed {frames} exposures on {target} in {filter} while seeing hovered around {seeing} arcsec. Only {bad} frames needed to be dropped due to brief wind gusts near {time}. The remaining priority fields are queued for tomorrow, and twilight flats are already done.',
    'Quick adjustment to the rest of the night {n} schedule after checking the latest seeing curve. Since we are holding {seeing} arcsec through {time}, I am moving {target} forward for {frames} deep exposures in {filter} before the moon rises. We can push the brighter calibration fields to the final hour.',
  ],
  'kofi': [
    'Just wrapped the midnight instrument check on night {n}. The primary mirror is holding steady at {temp} C, cryostat pressure looks nominal, and the filter wheel stepped cleanly into {filter} with zero backlash. Dome azimuth tracking handled {wind} km/h gusts fine, though I want day engineering to grease the east bogie.',
    'Heads up for everyone on shift: I paused tracking briefly at {time} to inspect a stray encoder warning on the {filter} wheel. After homing the mechanism and verifying the Hall sensor, it cycled ten times without a single fault. We are back on {target} now and clear to finish night {n}.',
  ],
  'mei': [
    'Finished running the full reduction pass for {target} at {time}. Out of {frames} raw frames in {filter}, the pipeline rejected {bad} for cosmic rays and tracking jitter, leaving a very clean coadd with {seeing} arcsec median resolution. Everything is mirrored to the valley archive and the morning report is uploaded.',
    'Checked the quality metrics on the {filter} sequence for {target} after seeing dipped to {seeing} arcsec. Even with {bad} frames flagged from the earlier wind spike, our stacked depth easily meets the program threshold across {frames} exposures. I will keep the raw backup on the summit server until the {time} sync finishes.',
  ],
  'tomasz': [
    'Operations update before the {time} shift change on night {n}. Both the primary grid feed and backup generator checked out clean, fuel reserves sit above eighty percent, and the summit road is clear past the lower gate. Day crew has the parts list for the supply truck arriving at noon.',
  ],
  'ravi': [
    'Weather briefing for the second half of night {n}: humidity is holding steady at {hum}% with summit temperatures near {temp} C and winds averaging {wind} km/h. The all-sky camera shows clear skies overhead with a thin band of cirrus staying far to the south. Expect stable {seeing} arcsec seeing past {time}.',
  ],
};
