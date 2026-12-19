# Build 17 native frame report

The [release workflow](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/workflows/clarity.yml?query=branch%3Arelease-ready) writes the measured table to this path in its runner checkout. Select the Build 17 run, then open the RG-4 summary or download the **slow-frames-after** artifact. The release QA download includes the table for that same commit.

The report requires three five-minute Concert and three five-minute Stress profiles. It lists the frame index, tick, app CPU, elapsed wall time and top spans for every interval above 15 ms. Nested spans overlap. A frame above 33 ms still fails the run. This source file predates the measured run and carries no acceptance credit.
