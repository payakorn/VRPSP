
struct Node
  id::Int
  earliest::Float64
  latest::Float64
end

struct Service
  id::Int
  duration::Float64
  compatible_vehi::BitVector
end

struct SynPreConstraint
  id::Int
  type::Symbol
  pre_serv::Service
  lat_serv::Service
  mind::Float64
  maxd::Float64
  function SynPreConstraint(id::Int, type::Symbol, pre_serv::Service, lat_serv::Service, mind::Float64, maxd::Float64)
    if type == :syn
      if !isapprox(mind, 0.0) || !isapprox(maxd, 0.0)
        throw("the synchronization must have mind=0 and maxd=0 now mind=$mind maxd=$maxd")
      end
    elseif type == :pre
      if mind >= maxd
        throw("the precedence must have mind < maxd now mind=$mind >= maxd=$maxd")
      end
    end
    return new(id, type, pre_serv, lat_serv, mind, maxd)
  end
end

struct NodeService
  node::Node
  service::Service
  synpre::Union{Nothing,SynPreConstraint}
end


mutable struct NSRegistry
  by_id::Dict{Int,NodeService}
  next_id::Base.RefValue{Int}
end

NSRegistry() = NSRegistry(Dict{Int,NodeService}(), Ref(zero(Int)))

function gen_id!(reg::NSRegistry)
  reg.next_id[] += one(Int)
  return reg.next_id[]
end

# Basic dictionary-like access
Base.getindex(reg::NSRegistry, sid) = reg.by_id[sid]
Base.length(reg::NSRegistry) = length(reg.by_id)
Base.isempty(reg::NSRegistry) = isempty(reg.by_id)
Base.keys(reg::NSRegistry) = keys(reg.by_id)
Base.values(reg::NSRegistry) = values(reg.by_id)

# Define iteration to yield (sid, ns) pairs
Base.iterate(reg::NSRegistry) = iterate(reg.by_id)
Base.iterate(reg::NSRegistry, state) = iterate(reg.by_id, state)

Base.show(io::IO, reg::NSRegistry) = print(io, "NSRegistry($(length(reg)))")

function add_ns!(reg::NSRegistry, nodeservice::NodeService)
  id = gen_id!(reg)
  reg.by_id[id] = nodeservice
end

function Example()
  n = Node(1, 0.0, 10.0)
  s1 = Service(1, 5.0, falses(3))
  s2 = Service(2, 7.0, trues(3))
  sp = SynPreConstraint(10, :syn, s1, s2, 0.0, 0.0)
  sp2 = SynPreConstraint(10, :pre, s1, s2, 0.0, 1.0)
  ns = NodeService(1, n, s1, sp)
  ns = NodeService(1, n, s1, nothing)
  return ns
end

function gen_reg(num_node::Int, num_ins::Int)
  data = load_ins_mankowska(num_node, num_ins)
  reg = NSRegistry()

  num_node = data[:patients] |> length
  num_vehi = data[:caregivers] |> length
  num_serv = data[:services] |> length

  # p = Tuple(data[:services][i][:default_duration] for i in 1:num_serv)
  p = [data[:services][i][:default_duration] for i in 1:num_serv]
  e = [0.0; [data[:patients][i][:time_window][1] for i in 1:num_node]]
  l = [1000.0; [data[:patients][i][:time_window][2] for i in 1:num_node]]

  # SYN, PRE, mind, maxd = _syn_pre_min_max(data)

  a = reshape(["s$i" in data[:caregivers][j][:abilities] for i in 1:num_serv for j in 1:num_vehi], (num_vehi, num_serv)) |> BitMatrix
  r = reshape(["s$iin" in item for iin in 1:num_serv for (ind, item) in enumerate([[data[:patients][i][:required_caregivers][j][:service] for j in 1:length(data[:patients][i][:required_caregivers])] for i in 1:num_node])], (num_node, num_serv)) |> BitMatrix
  r = [trues(1, num_serv); r]

  ar = a * r'

  d = reshape(vcat(Vector.(data[:distances])...), (num_node + 1, num_node + 1))

  #### find nodeservice by looking to r which store information ####
  nodeservices = findall(r)
  for cartesian_node_service in nodeservices
    nodetuple = cartesian_node_service.I
    if nodetuple[1] == 1
      continue
    end
    node = Node(nodetuple[1], e[nodetuple[1]], l[nodetuple[1]])
    service = Node(nodetuple[2], e[nodetuple[2]], l[nodetuple[2]])

    ns = NodeService(node, service, synpre)
    add_ns!(reg, ns)
  end
  return r
end

function get_filename_hhrsp(ins_name::String, folder::String, pattern::String)
  projectpath = joinpath(homedir(), "projects/")
  projectdir = joinpath(projectpath, "instances_solutions_hhrsp/")
  if !isdir(projectdir)
    mkpath(projectdir)
    try
      @info "cloning the repository from github: iolab-uniud/hhrsp"
      run(`git clone https://github.com/iolab-uniud/hhcrsp.git $(projectdir)`)
      @info "Repository cloned successfully into '$projectdir'."
    catch e
      error("error: cannot clone the repository, please try again.")
    end
  end

  insdir = joinpath(projectdir, "$(folder)/$(ins_name)/")

  files = Glob.glob(pattern, insdir)

  if files |> length > 1
    error("more than 1 file match the has the same name, please check the name of instances in $insdir")
    return nothing
  else
    return files[1]
  end
end


function get_ins_filename_Mankovska(str_contain::String)
  get_filename_hhrsp("mankowska", "instances", "*$(str_contain).json")
end


function get_sol_filename_Mankovska(str_contain::String)
  get_filename_hhrsp("mankowska", "solutions", "*$(str_contain)-*.json")
end


function load_ins_mankowska(num_node::Integer, num_ins::Integer)
  json_string = get_ins_filename_Mankovska("$(num_node)_$(num_ins)") |> read
  return JSON3.read(json_string)
end


function load_sol_mankowska2(num_node::Integer, num_ins::Integer)
  json_string = get_sol_filename_Mankovska("$(num_node)_$(num_ins)") |> read
  return JSON3.read(json_string)
end

