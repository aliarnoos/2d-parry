# **Experimental Testbed Game Design Specification**

This document defines the formal engineering and game design specification for a bespoke 2D pixel-art action-combat experimental testbed developed in Lua using the LÖVE 2D framework. Developed to support Master of Science research in Human-Computer Interaction (HCI), the testbed isolates temporal precision, feedforward multisensory augmentation, and fine motor skill acquisition. Mimicking the core combat loop of *Sekiro: Shadows Die Twice*, gameplay strictly focuses on parrying, counterattacking, and defeating the boss by successfully deflecting attacks a set number of times (X deflections) to break posture.

# **1\. Executive Summary & Experimental Purpose**

## **1.1 Research Objective**

The testbed investigates whether predictive (feedforward) tactile augmentation accelerates motor skill learning, reduces timing error dispersion, and facilitates temporal skill retention compared to unaugmented audiovisual baselines. High-precision parry and evasion systems serve as an ecologically valid proxy for rapid psychomotor reactions under stringent temporal budgets.

## **1.2 System Scope & Controlled Variables**

To guarantee internal validity and eliminate confounding covariates typical of commercial titles, the testbed operates under strict constraints:

* **Encounter Scope:** Single-player, single closed arena, single humanoid adversary.  
* **Excluded Systems:** Open-world navigation, inventory subsystems, consumables/healing flasks, character leveling, stamina meters, dynamic loot, and branching talent trees are completely omitted.  
* **Deterministic Execution:** The game simulation, kinematic physics updates, and experimental sequencing execute at deterministic update frequencies to maximize trial-to-trial reproducibility.

# **2\. Arena Architecture & Visual-Spatial Calibration**

## **2.1 Geometric Environment**

The test arena is a planar, 2D side-view single-screen proving ground with fixed boundary walls preventing participant escape while keeping all action within a static viewport. Rendered in a high-contrast, minimalist pixel-art style, ground and backdrop planes utilize neutral, muted tones free of visual noise, decorative parallax clutter, or uneven geometry that could disrupt optical motion cues or sprite recognition.

```
+====================== Fixed 2D Single-Screen Viewport ======================+
|                                                                            |
|   [Left Wall]                                                [Right Wall]  |
|        |               <====== Engagement Zone ======>               |     |
|        |                                                             |     |
|        |         [Player]                         [Boss]             |     |
|        |          (O-<)                            (>-O)             |     |
|   ======================================================================   |
|                         [Flat Ground Floor Plane]                          |
+============================================================================+
```

## **2.2 Visual Hierarchy & Lighting Calibration**

Visual rendering prioritizes crisp sprite readability and unambiguous pixel animation silhouettes:

* **Pixel Scaling & Filtering:** Strict integer pixel scaling utilizing nearest-neighbor texture filtering ensures razor-sharp sprite outlines without bilinear blur or spatial distortion.  
* **Silhouette Readability:** Hand-drawn 2D sprite frames provide distinct, high-contrast weapon keyframes and wind-up postures against the subdued, uncluttered backdrop.  
* **Visual FX Cleanliness:** Pixelated spark bursts and clash impacts are restricted to point-of-collision coordinates and execute within fixed lifespans (\<=120 ms) to avoid masking subsequent animation telegraphs.

## **2.3 Viewport Framing & Subsystem Isolation**

To eliminate camera motion artifacts and prevent manual orientation from confounding motor responses, the game employs a static 2D viewport:

* **Fixed Framing:** A stationary orthogonal 2D camera frames the entire arena within a single 1920x1080 display space, guaranteeing both combatants remain perpetually visible.  
* **Zero Scroll:** Horizontal and vertical camera scrolling are locked to eliminate perceptual parallax delays and ensure constant spatial reference points.  
* **Input Layer Purity:** Stick-based camera inputs are disconnected at the hardware abstraction layer, isolating all motor activity to combat locomotion and defensive timings.

# **3\. Player Mechanics & Gamepad Input Protocol**

Player inputs map to a standard low-latency gamepad polling at \>=250 Hz over a direct wired USB connection.

| Input Vector | Gamepad Action | Primary Function | State Constraints |
| :---- | :---- | :---- | :---- |
| **Left Analog Stick** | Axis XY Vector | Planar Locomotion | Horizontal linear locomotion across the 2D arena floor plane |
| **L1 / Left Bumper** | Digital Trigger | Deflect / Parry / Block | Instantaneous startup; conditional execution windows |
| **Circle / B Button** | Digital Face Button | Directional Quick-Step | Fixed vector dash with invincible frame window |
| **R1 / Right Bumper** | Digital Trigger | Standard Counter-Slash | Linear melee strike; triggers deathblow finisher upon posture break |

## **3.1 Deflection, Guard, & Anti-Spam Dynamics**

The combat mechanics mirror high-precision deflection systems modeled after Sekiro: Shadows Die Twice, centering on deflecting strikes, counterattacking, and defeating the adversary via posture breaks:

* **Deflection Window:** Activating L1 opens a temporal window of 150 ms centered symmetrically on the adversary's strike frame (-75 ms to \+75 ms relative to weapon collision). A successful deflection completely negates health damage, increments the boss's posture meter toward the X-parry threshold, emits a bright pixel spark flash, and plays a high-priority acoustic chime.  
* **Passive Guard:** Holding L1 or depressing the button earlier than the 75 ms lead threshold enters a guard stance. Guarding negates health damage but incurs player posture buildup, fails to advance the boss's deflection counter, and emits a dull thud cue.  
* **Input Spamming Penalties:** To prevent rapid oscillatory button mashing, each successive L1 depress occurring within a 450 ms window progressively decays the active parry window:  
  * First Press: 150 ms window  
  * Second Press (within 450 ms): 110 ms window  
  * Third+ Press (within 450 ms): 80 ms window  
    The penalty envelope resets to the base 150 ms tier once the input remains idle for 500 ms.

## **3.2 Directional Quick-Step Dodge**

Pressing the Circle/B button triggers an instantaneous 2D evasive dash along the current horizontal movement direction. The dash contains a deterministic 150 ms invulnerability frame (i-frame) window starting at Frame 0\. The quick-step serves as the mandatory countermeasure against perilous unblockable attacks.

## **3.3 Posture, Health, & Automated State Recovery**

Combat telemetry and participant state rely on a clean pixel-art HUD layout:

* **Health (Vitality):** Depleted exclusively upon receiving unmitigated physical hits. Reaching zero triggers trial failure.  
* **Posture & Parries-to-Kill Counter:** Deflections directly fill the boss’s posture bar and decrement a discrete counter ("X Parries Remaining"). Upon achieving the required target count of successful deflections (posture break), a 1,200 ms stagger window opens, enabling a lethal finishing blow via R1 counter-slash.  
* **Trial Reset:** When either entity’s posture breaks or health depletes, the current combat run terminates. The testbed executes an in-memory reset within 200 ms, zeroing kinematics and repositioning both actors without asset reloads.

# **4\. Boss Design & Deterministic Attack Move Repertoire**

The adversary is a 2D pixel-art humanoid swordsman rendered with distinct silhouette keyframes, wielding an elongated odachi with an emissive pixel edge to maximize optical motion cue detection and peripheral timing accuracy.

```
Pattern 1: [ Wind-Up: 650 ms ]------------------>[ Window: 150 ms ]
Pattern 2: [ Wind-Up: 600 ms ]->[ Win: 150 ms ]->[ Pause: 450 ms ]->[ Wind-Up: 200 ms ]->[ Win: 150 ms ]
Pattern 3: [ Wind-Up: 1100 ms (Stance Hold) ]--->[ Window: 150 ms ]
Pattern 4: [ Perilous Telegraph: 800 ms (Audio/Visual Kanji) ]---->[ Dodge Window: 150 ms ]
```

## **4.1 Move Specifications**

| Pattern ID | Attack Classification | Total Wind-Up | Active Window | Failure Condition | Defensive Counter |
| :---- | :---- | :---- | :---- | :---- | :---- |
| **ATK-01** | Standard Horizontal Slash | 650 ms | 150 ms | Guard / Hit Taken | Deflect (L1) |
| **ATK-02** | Rhythmic Two-Hit Combo | 600 ms \+ 450 ms int | 150 ms each | Guard / Hit Taken | Double Deflect (L1, L1) |
| **ATK-03** | Delayed Overhead Cleave | 1,100 ms | 150 ms | Guard / Posture Crush | Delayed Deflect (L1) |
| **ATK-04** | Perilous Horizontal Sweep | 800 ms | 150 ms | Guard Ineffective / Hit | Quick-Step Dodge (Circle) |

* **ATK-01 (Standard Horizontal Slash):** Kinematic draw from the left hip across a linear arc. Designed to establish baseline reaction capability.  
* **ATK-02 (Two-Hit Rhythmic Combo):** Strike one initiates with a 600 ms telegraph. Strike two triggers automatically 450 ms after impact of the first strike, demanding cadence adherence.  
* **ATK-03 (Delayed Overhead Cleave):** The adversary raises the odachi vertically for 700 ms, holds the apex pose in a kinematic stall for 400 ms, then accelerates downward in 50 ms. Designed specifically to trap premature reactions and evaluate anticipatory suppression.  
* **ATK-04 (Perilous Sweep):** Unblockable horizontal strike accompanied by a high-contrast red glyph projection and a distinct 800 Hz acoustic ping. Standard deflections fail; the player must execute a directional quick-step dodge.

## **4.2 Trial Progression Protocols**

The testbed operates in two selectable sequencer modes:

* **Deterministic / Scripted Mode:** Employs a pre-compiled, counterbalanced pseudo-random Latin square sequence of patterns. All participants receive identical attack permutations, ensuring standardized testing across experimental cohorts.  
* **Adaptive / Controlled-RNG Mode:** Dynamically selects moves using weighted probability queues to prevent pattern memorization while enforcing uniform cumulative distributions across blocks.

# **5\. Multimodal Feedback & Haptic Architecture**

## **5.1 Architecture Pipeline**

The testbed integrates external haptic hardware through a deterministic, low-latency communication bus:

```
+------------------------------------------------------------------------+
| LÖVE 2D Game Loop (Lua / Deterministic Step: 120 Hz)                   |
|   |-- Animation Event Hook (Wind-Up Inception Frame)                   |
|   +-- Serial Transmission (Lua Serial Bridge / 115,200 Baud / Binary)  |
+------------------------------------------------------------------------+
                                  |
                                  v
+------------------------------------------------------------------------+
| Microcontroller Subsystem (ESP32 / FreeRTOS Core 1)                    |
|   |-- Packet Parsing (< 1.5 ms interrupt latency)                     |
|   +-- DRV2605L Haptic Driver via I2C Fast-Mode (400 kHz)              |
+------------------------------------------------------------------------+
                                  |
                                  v
+------------------------------------------------------------------------+
| Transducer Output                                                      |
|   +-- Linear Resonant Actuator (LRA) Mounted to Index Finger / Trigger |
+------------------------------------------------------------------------+
```

## **5.2 Experimental Conditions**

The architecture supports clean between-subject and within-subject testing configurations:

* **Condition 1 (Baseline Control):** Standard audiovisual cues only. Visual animation telegraph and ambient combat sound effects. No haptic stimulation.  
* **Condition 2 (Constant Predictive Haptic Cue):** A 175 Hz sinusoidal feedforward vibration burst delivered via an LRA directly to the participant's primary trigger finger. The cue fires at a calibrated lead time (e.g., exactly 200 ms prior to the parry window center), acting as a tactile pacing signal.  
* **Condition 3 (Adaptive Fading Predictive Cue):** The predictive cue begins at 100% target amplitude (1.8 G peak). Across successful performance streaks, amplitude scales down linearly:  
  * Reduction: 10% amplitude reduction per successful consecutive parry.  
  * Restoration: 25% amplitude restoration per timing failure or missed hit.  
  * Objective: Facilitates internal motor schema internalization while measuring dependence on external feedforward cues.  
* **Condition 4 (Reactive Haptic Comparator \- Optional):** Standard unaugmented visual telegraphs during wind-up, paired with a non-predictive 80 ms impact rumble delivered post-strike to decouple feedforward haptics from tactile confirmation.

# **6\. Telemetry Specifications & Data Serialization**

Telemetry runs asynchronously on a dedicated worker thread, buffering trial parameters to RAM and flushing to structured CSV and JSON outputs at trial completion to prevent disk I/O bottlenecks.

```
       [ Input Polling ]           [ Target Window ]
               |                           |
               |                           |
  -------------+---------------------------*----------------------------> Time (ms)
               ^                           ^
               |                           |
       Player Input Time            Window Center (Impact)
               \___________________________/
                             |
                   Signed Timing Error (ms)
              (Negative = Early | Positive = Late)
```

## **6.1 Telemetry Data Dictionary**

| Variable Field | Data Type | Units / Format | Technical Description |
| :---- | :---- | :---- | :---- |
| `trial_id` | Integer | Scalar index | Monotonically increasing trial index |
| `participant_id` | String | UTF-8 String | Anonymous participant identifier code |
| `condition_id` | String | Categorical | Control, Predictive, Adaptive, Reactive |
| `phase_id` | String | Categorical | Baseline, Acquisition, Retention |
| `attack_pattern_id` | String | Token | ATK-01, ATK-02, ATK-03, ATK-04 |
| `timestamp_windup_start` | Float | Milliseconds | Global system timestamp at first telegraph frame |
| `timestamp_window_center` | Float | Milliseconds | Exact theoretical collision timestamp |
| `timestamp_player_input` | Float | Milliseconds | Timestamp of the first defensive action |
| `signed_timing_error` | Float | Milliseconds | Signed delta (\$t\_{\\text{input}} \- t\_{\\text{center}}\$); negative \= early, positive \= late |
| `outcome_classification` | String | Categorical Enum | PerfectParry, GuardBlock, LateHit, PerfectDodge, FailedDodge, Miss |
| `spam_input_count` | Integer | Scalar integer | Number of extraneous L1 presses within 500 ms preceding impact |
| `haptic_amplitude_gain` | Float | Normalized \[0.0 \- 1.0\] | Relative amplitude of predictive tactile pulse applied |

## **6.2 JSON Data Serialization Example**

```
{
  "session_metadata": {
    "participant_id": "P042",
    "experiment_condition": "ADAPTIVE_PREDICTIVE_HAPTIC",
    "phase": "ACQUISITION",
    "refresh_rate_hz": 120,
    "input_polling_hz": 500
  },
  "trial_record": {
    "trial_id": 14,
    "attack_pattern_id": "ATK-03",
    "timestamp_windup_start": 412089.42,
    "timestamp_window_center": 413189.42,
    "timestamp_player_input": 413181.18,
    "signed_timing_error_ms": -8.24,
    "outcome_classification": "PerfectParry",
    "spam_input_count": 0,
    "haptic_cues": {
      "cue_triggered": true,
      "lead_time_ms": 200.0,
      "delivered_amplitude_pct": 0.60
    }
  }
}
```

# **7\. Experimental Rig Configuration & Hardware Interfaces**

To reproduce this experimental apparatus, deploy hardware conforming to the following interfaces:

* **Primary Display:** 24.5-inch 1920x1080 Fast-IPS panel operating at a fixed 144 Hz with V-Sync disabled and variable refresh rate (G-Sync/FreeSync) active.  
* **Input Controller:** Direct wired connection to an eSports-grade gamepad polled via raw input APIs.  
* **Haptic Microcontroller:** ESP32-S3 microcontroller communicating across a native High-Speed USB CDC serial port at 115,200 baud.  
* **Haptic Actuator:** Linear Resonant Actuator (LRA, resonant frequency \~175 Hz) affixed to the underside of the player's primary trigger finger via custom ergonomic enclosures, driven by a Texas Instruments DRV2605L motor driver operating in RTP (Real-Time Playback) mode.

