+incdir+../sequences
+incdir+../testcases
+incdir+../tb
+incdir+../regmodel
+incdir+../regmodel/register

// VIP agents
-f ../vip/apb_vip/apb_vip.f
-f ../vip/i2c_vip/i2c_vip.f

// Register model, environment, sequences, tests, top (in package order)
../regmodel/register/i2c_register_pkg.sv
../regmodel/i2c_regmodel_pkg.sv
../tb/env_pkg.sv
../sequences/seq_pkg.sv
../testcases/test_pkg.sv
../tb/testbench.sv
