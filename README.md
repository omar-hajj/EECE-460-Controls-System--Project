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

## Notes

- Friction limited performance more than the linear designs did. Every controller needs dead-zone compensation (about 20 % offset for Objective 1) to keep the cart from stalling near the target.
- As extra work, we tried LQR and a TD3 reinforcement-learning agent for Objectives 1 and 3. Neither was selected. In simulation, LQR with a band-limited integrator met every Objective 3 spec.

The full write-up, with derivations, plots and rig data, is in `EECE_460_Final_Report.pdf`.

## Tools

MATLAB, Simulink, Control System Toolbox, Reinforcement Learning Toolbox
