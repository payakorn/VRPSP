module VRPSP

using Revise, Gurobi, JuMP, JSON3, YAML, Glob

const pool_colors = [
  :normal, :red, :green, :yellow, :blue, :magenta, :cyan,
  :light_red, :light_green, :light_yellow, :light_blue, :light_magenta, :light_cyan
]

include("main.jl")

end # module VRPSP
