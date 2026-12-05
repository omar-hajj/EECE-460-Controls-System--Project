# Linear-Guide Position and Anti-Sway Gantry Control

EECE 460 (Control Systems) course project at the American University of Beirut.

**Team:** Omar El Hajj, Karim Sadek, Houssein Karnib

A belt-driven cart on a T-slot rail carries a freely hanging pendulum. A brushed DC motor drives the cart, and two encoders measure the cart position and the swing angle. We modeled the rig, designed classical controllers by root locus and frequency response, and tested them on the hardware (Arduino Nano 33 BLE, Simulink external mode, 10 ms sample time).

## Objectives and results

| Objective | Task | Selected controller | Rig result |
|---|---|---|---|
| 1 | Position the cart, pendulum locked | Band-limited PI, $C(s) = 530 + \frac{1000}{s}$ | Settles in under 1 s, final error ≤ 0.72 mm, overshoot ≤ 3.5 % |
| 2 | Damp the swing after a tap, cart free | Lead, $G_c(s) = 17.26\,\frac{s + 7.16}{s + 31.6}$ | Back inside ±3° in 0.6–0.9 s |
| 3 | Move the cart 0.3 m while limiting swing | Cascade: lag-lead outer loop around the Objective 2 PD | Settles in 1.66 s, peak swing under 10° |

**Specs (0.3 m step):** overshoot ≤ 10 %, within ±3 mm by 2 s, swing ≤ 20°, swing within ±3° by 1.5 s.

## Model

Gray-box models were built from first principles and fitted to step, ramp, free-swing and sine tests on the rig. The cart model from duty cycle (%) to position (m) is

$$
G_x(s) = \frac{0.0890\, e^{-0.01s}}{s\,(s + 9.615)}
$$

and the pendulum has $\omega_p = 6.89$ rad/s and $\zeta_p = 0.024$. A second, frequency-response model was used to check the stability margins of every final design.

## Controller design

The specs translate into design targets: 10 % overshoot needs $\zeta \ge 0.591$, and settling into a 1 % band within 2 s needs $\zeta\omega_n \ge 2.3\ \text{s}^{-1}$. Every controller is followed by the same kind of dead-zone compensation and a ±100 % saturation, then discretized at $T = 10$ ms.

### Objective 1: cart position (pendulum locked)

Single loop on the cart position, $e = x_{ref} - x$, designed on $G_x(s)$.

- **P:** $K_p = 530$ places the poles at $-4.81 \pm j4.91$ ($\zeta = 0.70$). It's fast but stalls a few mm short wherever friction is high.
- **Lead:** zero on the motor pole, $C(s) = 2290\,\frac{s + 9.615}{s + 20}$. This was the fastest on short moves, but it stuck 3.75 mm short on two runs.
- **Band-limited PI (selected):**

$$
C(s) = 530 + \frac{1000}{s}
$$

The integral is held at zero while $|e| \ge 10$ mm, so the approach is pure P and the integral only acts to push a stuck cart through breakaway friction. Dead-zone compensation adds $u_0 = 20\,\%$ in the direction of the command, with a 1 mm deadband. The phase margin is 54.7° and the gain margin 28.1 dB, with the integral always on as the worst case.

### Objective 2: anti-sway (cart free)

Single loop on the swing angle with $\theta_{ref} = 0$. The plant gain is negative (the pendulum lags the cart), so the loop uses $u = C(s)\,\theta$ on

$$
G_\theta(s) = \frac{-0.4460\, s\, e^{-0.01s}}{(s + 9.642)(s^2 + 0.434s + 49)}
$$

The targets are $\zeta = 0.707$ and $\zeta\omega_n = 4\ \text{s}^{-1}$, so poles at $-4 \pm j4$ and a phase margin of at least 65.5°. Proportional control alone tops out at $\zeta \approx 0.28$, so the loop needs phase lead.

- **PD:** $C(s) = 3.91 + 0.412s$, with a phase margin of 84.8° and a gain margin of 23.5 dB. It needs a derivative filter on the rig.
- **Lead (selected):**

$$
G_c(s) = 17.26\,\frac{s + 7.16}{s + 31.6}
$$

This gives a phase margin of 65.3° at 15 rad/s, a gain margin of 18.2 dB, and dominant poles at $-4.49 \pm j3.15$ ($\zeta = 0.82$). The root-locus and Bode designs agreed on the zero and pole to within about 10 %. The pole bounds the high-frequency gain, so less encoder noise reaches the motor. Dead-zone compensation adds an 11 % boost, with a ±3 % band.

### Objective 3: positioning with anti-sway (cascade)

The outer loop turns the position error into a swing-angle reference, and the inner loop (the Objective 2 PD) tracks it:

$$
\theta_{ref} = C_x(s)\,(x_{ref} - x), \qquad u = C_\theta(s)\,(\theta_{ref} - \theta), \qquad C_\theta(s) = -(3.91 + 0.412s)
$$

Closing the inner loop gives the outer-loop plant

$$
L_2(s) = \frac{4.73\,(s + 9.488)(s^2 + 0.326s + 47.44)}{s\,(s + 45.85)(s^2 + 5.335s + 28.97)}
$$

No proportional gain settles within 2 s, and a PI overshoots by 20 %, so the outer loop needs lead.

- **Lag-lead (selected):** the lead zero cancels the real pole at $-10.05$, and the lag pair raises the low-frequency gain by 20:

$$
C^+(s) = 5.017\,\frac{(s + 10.05)(s + 0.01)}{(s + 40)(s + 0.0005)}
$$

The dominant poles sit at $-2.68 \pm j3.46$ ($\zeta = 0.61$). The phase margin is 69.6° on the design model, and 83.7° with a 17.0 dB gain margin on the combined model. A reference prefilter $F(s) = 0.9953\,\frac{s + 0.01005}{s + 0.01}$ cancels the slow lag pole in the step response, and the deadzone compensation is ±16 %.
- **PID (alternative):** a frequency-domain PID also met every spec on the rig and settled faster (1.03 s). It swung about 6° more, though, and needed a low-pass filter.

## Notes

- Friction limited performance more than the linear designs did. Every controller needs dead-zone compensation (about 20 % offset for Objective 1) to keep the cart from stalling near the target.
- As extra work, we tried LQR and a TD3 reinforcement-learning agent for Objectives 1 and 3. Neither was selected. In simulation, LQR with a band-limited integrator met every Objective 3 spec.

The full write-up, with derivations, plots and rig data, is in `EECE_460_Final_Report.pdf`.

## Tools

MATLAB, Simulink, Control System Toolbox, Reinforcement Learning Toolbox
