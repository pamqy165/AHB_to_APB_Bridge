// ------------------------------------------------------------
// Include directories
// ------------------------------------------------------------
+incdir+${BRIDGE_ROOT}/common
+incdir+${AHB_AGT_ROOT}
+incdir+${APB_AGT_ROOT}
+incdir+${BRIDGE_ROOT}/sequences
+incdir+${BRIDGE_ROOT}/sva
+incdir+${BRIDGE_ROOT}/tb
+incdir+${BRIDGE_ROOT}/testcase

${BRIDGE_ROOT}/common/definitions.sv

// Compilation VIP design (agent) list
-f ${AHB_AGT_ROOT}/ahb_agt.f
-f ${APB_AGT_ROOT}/apb_agt.f

// Compilation Environment
${BRIDGE_ROOT}/tb/env_pkg.sv
${BRIDGE_ROOT}/sequences/seq_pkg.sv
${BRIDGE_ROOT}/testcase/test_pkg.sv
// SVA (bo comment khi da viet xong)
// ${BRIDGE_ROOT}/sva/ahb_sva.sv
// ${BRIDGE_ROOT}/sva/apb_sva.sv
// ${BRIDGE_ROOT}/sva/bridge_sva.sv
${BRIDGE_ROOT}/tb/testbench.sv
